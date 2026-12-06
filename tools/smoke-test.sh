#!/bin/bash
# curl checks against a running server with a seeded database.
# Usage: tools/smoke-test.sh [base-url]     (default http://localhost:4000)
# Creates and removes its own records; seed data is left as it was.
BASE=${1:-http://localhost:4000}
JAR=$(mktemp)
pass=0; fail=0
check() { # name expected actual
  if [ "$2" == "$3" ]; then pass=$((pass+1)); echo "ok   $1"; else fail=$((fail+1)); echo "FAIL $1: expected [$2] got [$3]"; fi
}
code() { curl -s -o /dev/null -w "%{http_code}" -b "$JAR" -c "$JAR" "$@"; }
body() { curl -s -b "$JAR" -c "$JAR" "$@"; }
J() { node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{let v=JSON.parse(s);console.log(eval("v"+process.argv[1]))})' "$1"; }
JSON='Content-Type: application/json'
N=$RANDOM
# removes a test user: sign in as that user (own cookie jar), then delete itself
rmuser() { # username id
  T=$(mktemp)
  curl -s -o /dev/null -c "$T" -X POST -H "$JSON" -d "{\"username\":\"$1\",\"password\":\"pw\"}" $BASE/api/users/signin
  curl -s -o /dev/null -b "$T" -X DELETE $BASE/api/users/$2
  rm -f "$T"
}

echo "-- connection and Lab 5"
check "lab6 status" "true" "$(body $BASE/lab6/status | J .connected)"
check "hello" "Life is good!" "$(body $BASE/hello)"
check "lab5 add" "42" "$(body $BASE/lab5/add/12/30)"

echo "-- signed out"
check "profile 401" "401" "$(code -X POST $BASE/api/users/profile)"
check "courses signed out" "5" "$(body $BASE/api/courses | J .length)"
check "modules RS101 count" "3" "$(body $BASE/api/courses/RS101/modules | J .length)"
check "modules RS101 first has lessons" "true" "$(body $BASE/api/courses/RS101/modules | J '[0].lessons.length>0')"
check "assignments RS101 first has points" "true" "$(body $BASE/api/courses/RS101/assignments | J '[0].points>0')"
check "my courses current 401" "401" "$(code $BASE/api/users/current/courses)"
check "create course 401" "401" "$(code -X POST -H "$JSON" -d '{"name":"x"}' $BASE/api/users/current/courses)"

echo "-- users"
check "signin bad 401" "401" "$(code -X POST -H "$JSON" -d '{"username":"iron_man","password":"nope"}' $BASE/api/users/signin)"
check "signin bad message" "Unable to login. Try again later." "$(body -X POST -H "$JSON" -d '{"username":"iron_man","password":"nope"}' $BASE/api/users/signin | J .message)"
SIGNIN=$(body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin)
check "signin" "iron_man" "$(echo "$SIGNIN" | J .username)"
check "signin has no password" "false" "$(echo "$SIGNIN" | J ';"password" in v')"
check "profile" "iron_man" "$(body -X POST $BASE/api/users/profile | J .username)"
check "profile has no password" "false" "$(body -X POST $BASE/api/users/profile | J ';"password" in v')"
check "signup duplicate 400" "400" "$(code -X POST -H "$JSON" -d '{"username":"iron_man","password":"x"}' $BASE/api/users/signup)"
check "signup duplicate message" "Username already in use" "$(body -X POST -H "$JSON" -d '{"username":"iron_man","password":"x"}' $BASE/api/users/signup | J .message)"
check "my courses (iron_man)" "true" "$(body $BASE/api/users/current/courses | J '.length>0')"
check "my courses are course objects" "true" "$(body $BASE/api/users/current/courses | J '[0].name!==undefined&&v[0]._id!==undefined')"
check "list users" "9" "$(body $BASE/api/users | J .length)"
check "users list has no password" "false" "$(body $BASE/api/users | J ';JSON.stringify(v).includes("password")')"
check "course users has no password" "false" "$(body $BASE/api/courses/RS101/users | J ';JSON.stringify(v).includes("password")')"
check "signed out users list 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" $BASE/api/users)"
check "signed out course users 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" $BASE/api/courses/RS101/users)"
check "filter role" "true" "$(body "$BASE/api/users?role=FACULTY" | J '.length>0&&v.every(u=>u.role==="FACULTY")')"
check "filter name" "true" "$(body "$BASE/api/users?name=sta" | J '.some(u=>u.lastName==="Stark")')"
check "get user" "iron_man" "$(body $BASE/api/users/123 | J .username)"
check "get missing user 404" "404" "$(code $BASE/api/users/nope)"
MADEJSON="{\"username\":\"made$N\",\"password\":\"pw\"}"
check "POST /api/users signed out 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d "$MADEJSON" $BASE/api/users)"
# the new user comes from signup, which also signs it in
NEWID=$(body -X POST -H "$JSON" -d "{\"username\":\"smoke$N\",\"password\":\"pw\",\"firstName\":\"Smoke\",\"lastName\":\"Test\"}" $BASE/api/users/signup | J ._id)
check "create user has id" "true" "$([ -n "$NEWID" ] && [ "$NEWID" != "undefined" ] && echo true || echo false)"
MADE=$(body -X POST -H "$JSON" -d "{\"username\":\"made$N\",\"password\":\"pw\",\"role\":\"FACULTY\"}" $BASE/api/users)
check "POST /api/users cannot pick FACULTY" "STUDENT" "$(echo "$MADE" | J .role)"
check "POST /api/users duplicate username 409" "409" "$(code -X POST -H "$JSON" -d "$MADEJSON" $BASE/api/users)"
rmuser "made$N" "$(echo "$MADE" | J ._id)"
body -X POST -H "$JSON" -d "{\"username\":\"smoke$N\",\"password\":\"pw\"}" $BASE/api/users/signin > /dev/null
check "signed out cannot update user 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X PUT -H "$JSON" -d '{"firstName":"x"}' $BASE/api/users/$NEWID)"
check "signed out cannot delete user 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X DELETE $BASE/api/users/$NEWID)"
check "user still there" "smoke$N" "$(body $BASE/api/users/$NEWID | J .username)"
body -X POST -H "$JSON" -d "{\"username\":\"smoke$N\",\"password\":\"pw\"}" $BASE/api/users/signin > /dev/null
check "update user (self)" "Updated" "$(body -X PUT -H "$JSON" -d '{"firstName":"Updated"}' $BASE/api/users/$NEWID | J .firstName)"
check "update keeps other fields" "Test" "$(body $BASE/api/users/$NEWID | J .lastName)"
LOGIN_OLD="{\"username\":\"smoke$N\",\"password\":\"pw\"}"
LOGIN_NEW="{\"username\":\"smoke$N\",\"password\":\"pw2\"}"
check "update response has no password" "false" "$(body -X PUT -H "$JSON" -d '{"password":""}' $BASE/api/users/$NEWID | J ';"password" in v')"
check "blank password keeps old" "200" "$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d "$LOGIN_OLD" $BASE/api/users/signin)"
body -X PUT -H "$JSON" -d '{"password":"pw2"}' $BASE/api/users/$NEWID > /dev/null
check "new password works" "200" "$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d "$LOGIN_NEW" $BASE/api/users/signin)"
check "old password stops working" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d "$LOGIN_OLD" $BASE/api/users/signin)"
check "delete user (self) returns removed user" "$NEWID" "$(body -X DELETE $BASE/api/users/$NEWID | J ._id)"
check "deleted user, signed out 401" "401" "$(code $BASE/api/users/$NEWID)"
STUDENT=$(body -X POST -H "$JSON" -d "{\"username\":\"student$N\",\"password\":\"pw\"}" $BASE/api/users/signup)
check "signup without role is STUDENT" "STUDENT" "$(echo "$STUDENT" | J .role)"
STUDENT_ID=$(echo "$STUDENT" | J ._id)
# the signed-in user is now student$N, never a seed user; remove it after the checks below
check "student cannot update other user 403" "403" "$(code -X PUT -H "$JSON" -d '{"firstName":"x"}' $BASE/api/users/123)"
check "student cannot delete other user 403" "403" "$(code -X DELETE $BASE/api/users/123)"
check "other user still there" "iron_man" "$(body $BASE/api/users/123 | J .username)"
check "student cannot create course 403" "403" "$(code -X POST -H "$JSON" -d '{"name":"x"}' $BASE/api/users/current/courses)"
check "student cannot POST /api/courses 403" "403" "$(code -X POST -H "$JSON" -d '{"name":"x"}' $BASE/api/courses)"
check "student cannot update course 403" "403" "$(code -X PUT -H "$JSON" -d '{"name":"x"}' $BASE/api/courses/RS101)"
check "student cannot delete course 403" "403" "$(code -X DELETE $BASE/api/courses/RS101)"
check "course still there" "true" "$(body $BASE/api/courses | J ".some(c=>c._id==='RS101')")"
body -X DELETE $BASE/api/users/$STUDENT_ID > /dev/null
# faculty code: FACULTY_CODE in .env (dev value below)
CODE=${FACULTY_CODE:-kambaz-faculty-2026}
NOCODE="{\"username\":\"nocode$N\",\"password\":\"pw\",\"role\":\"FACULTY\"}"
BADCODE="{\"username\":\"badcode$N\",\"password\":\"pw\",\"role\":\"FACULTY\",\"facultyCode\":\"nope\"}"
BADLOGIN="{\"username\":\"badcode$N\",\"password\":\"pw\"}"
check "signup FACULTY without code 403" "403" "$(code -X POST -H "$JSON" -d "$NOCODE" $BASE/api/users/signup)"
check "signup FACULTY bad code message" "Invalid faculty code" "$(body -X POST -H "$JSON" -d "$BADCODE" $BASE/api/users/signup | J .message)"
check "bad code created no user" "401" "$(code -X POST -H "$JSON" -d "$BADLOGIN" $BASE/api/users/signin)"
ADMINUP=$(body -X POST -H "$JSON" -d "{\"username\":\"admin$N\",\"password\":\"pw\",\"role\":\"ADMIN\",\"facultyCode\":\"$CODE\"}" $BASE/api/users/signup)
check "signup ADMIN becomes STUDENT" "STUDENT" "$(echo "$ADMINUP" | J .role)"
body -X DELETE $BASE/api/users/$(echo "$ADMINUP" | J ._id) > /dev/null
# the course checks below need a faculty user, so the signup user asks for FACULTY
SIGNUP="{\"username\":\"signup$N\",\"password\":\"pw\",\"role\":\"FACULTY\",\"facultyCode\":\"$CODE\"}"
check "signup new" "signup$N" "$(body -X POST -H "$JSON" -d "$SIGNUP" $BASE/api/users/signup | J .username)"
check "signup with role FACULTY" "FACULTY" "$(body -X POST $BASE/api/users/profile | J .role)"
SIDNAME=$(body -X POST $BASE/api/users/profile | J .username)
if [ "$SIDNAME" != "signup$N" ]; then
  echo "stop: signed-in user is [$SIDNAME], not the signup test user; seed users would be edited"
  exit 1
fi
SID=$(body -X POST $BASE/api/users/profile | J ._id)
check "user cannot make self ADMIN" "FACULTY" "$(body -X PUT -H "$JSON" -d '{"role":"ADMIN"}' $BASE/api/users/$SID | J .role)"
check "profile edit saves" "Edited" "$(body -X PUT -H "$JSON" -d '{"firstName":"Edited"}' $BASE/api/users/$SID | J .firstName)"
check "session reflects edit" "Edited" "$(body -X POST $BASE/api/users/profile | J .firstName)"

echo "-- courses, enrollments (signed in as faculty signup$N)"
CID=$(body -X POST -H "$JSON" -d '{"name":"Smoke course","number":"SM1","credits":3}' $BASE/api/users/current/courses | J ._id)
check "course created, enrolled" "true" "$(body $BASE/api/users/current/courses | J ".some(c=>c._id==='$CID')")"
check "users for course" "$SID" "$(body $BASE/api/courses/$CID/users | J '[0]._id')"
check "update course" "Renamed" "$(body -X PUT -H "$JSON" -d '{"name":"Renamed"}' $BASE/api/courses/$CID | J .name)"
check "unenroll" "200" "$(code -X DELETE $BASE/api/users/current/courses/$CID)"
check "unenrolled" "0" "$(body $BASE/api/courses/$CID/users | J .length)"
check "faculty still sees authored course" "true" "$(body $BASE/api/users/current/courses | J ".some(c=>c._id==='$CID')")"
check "enroll" "200" "$(code -X POST $BASE/api/users/$SID/courses/$CID)"
check "enroll twice does not crash" "200" "$(code -X POST $BASE/api/users/$SID/courses/$CID)"
check "still one enrollment" "1" "$(body $BASE/api/courses/$CID/users | J .length)"
check "faculty cannot enroll in other faculty course" "403" "$(code -X POST $BASE/api/users/current/courses/RS101)"
check "faculty enroll 403 message" "Not your course" "$(body -X POST $BASE/api/users/$SID/courses/RS101 | J .message)"
check "faculty not saved in other course" "false" "$(body $BASE/api/courses/RS101/users | J ".some(u=>u._id==='$SID')")"
MID=$(body -X POST -H "$JSON" -d '{"name":"Smoke module"}' $BASE/api/courses/$CID/modules | J ._id)
check "module belongs to course" "$CID" "$(body $BASE/api/courses/$CID/modules | J '[0].course')"
check "update module" "Mod2" "$(body -X PUT -H "$JSON" -d '{"name":"Mod2"}' $BASE/api/modules/$MID | J .name)"
check "delete module" "200" "$(code -X DELETE $BASE/api/modules/$MID)"
AID=$(body -X POST -H "$JSON" -d '{"title":"Smoke A","points":5}' $BASE/api/courses/$CID/assignments | J ._id)
check "assignment belongs to course" "$CID" "$(body $BASE/api/courses/$CID/assignments | J '[0].course')"
check "update assignment" "7" "$(body -X PUT -H "$JSON" -d '{"points":7}' $BASE/api/assignments/$AID | J .points)"
check "delete assignment" "200" "$(code -X DELETE $BASE/api/assignments/$AID)"
check "delete course" "200" "$(code -X DELETE $BASE/api/courses/$CID)"
check "course enrollments removed" "0" "$(body $BASE/api/courses/$CID/users | J .length)"
check "course gone from list" "false" "$(body $BASE/api/courses | J ".some(c=>c._id==='$CID')")"
check "signout" "200" "$(code -X POST $BASE/api/users/signout)"
check "profile after signout 401" "401" "$(code -X POST $BASE/api/users/profile)"
# remove the signup user (seed users are never touched)
rmuser "signup$N" "$SID"

echo "-- quizzes and attempts (faculty nick_fury, student iron_man; only records made here are changed)"
check "quizzes signed out 401" "401" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/courses/RS101/quizzes)"
body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin > /dev/null
check "student cannot create quiz 403" "403" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/courses/RS101/quizzes)"
check "student cannot update seed quiz 403" "403" "$(code -X PUT -H "$JSON" -d '{"title":"x"}' $BASE/api/quizzes/q-rocket-basics)"
check "student cannot delete seed quiz 403" "403" "$(code -X DELETE $BASE/api/quizzes/q-rocket-basics)"
check "student cannot preview 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/q-rocket-basics/preview)"
check "student list hides unpublished" "false" "$(body $BASE/api/courses/RS101/quizzes | J ".some(q=>q._id==='q-propulsion-survey')")"
check "student sees published" "true" "$(body $BASE/api/courses/RS101/quizzes | J ".some(q=>q._id==='q-rocket-basics')")"
check "student list has no answers" "false" "$(body $BASE/api/courses/RS101/quizzes | J '.some(q=>JSON.stringify(q).includes("correct"))')"
check "student GET quiz has no answers" "false" "$(body $BASE/api/quizzes/q-rocket-basics | J '.questions.some(q=>"answers" in q||"correctAnswer" in q||q.choices.some(c=>"correct" in c))')"
check "student GET unpublished 404" "404" "$(code $BASE/api/quizzes/q-propulsion-survey)"
check "student leaves course" "200" "$(code -X DELETE $BASE/api/users/current/courses/RS101)"
check "student left RS101" "false" "$(body $BASE/api/users/current/courses | J ".some(c=>c._id==='RS101')")"
check "student rejoins course" "200" "$(code -X POST $BASE/api/users/123/courses/RS101)"
check "student GET missing quiz 404" "404" "$(code $BASE/api/quizzes/nope)"
check "attempt on closed quiz 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/q-old-launch/attempts)"
check "attempt on unpublished quiz 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/q-propulsion-survey/attempts)"
check "seed quiz untouched by student" "0" "$(body $BASE/api/quizzes/q-rocket-basics/attempts/current | J .attemptsUsed)"

body -X POST -H "$JSON" -d '{"username":"nick_fury","password":"fury123"}' $BASE/api/users/signin > /dev/null
check "faculty courses are the authored ones" "CS4550,RS101,RS103" "$(body $BASE/api/users/current/courses | J '.map(c=>c._id).sort().join()')"
check "faculty list sees unpublished" "true" "$(body $BASE/api/courses/RS101/quizzes | J ".some(q=>q._id==='q-propulsion-survey')")"
check "faculty GET quiz has answers" "true" "$(body $BASE/api/quizzes/q-rocket-basics | J '.questions[0].choices.some(c=>c.correct)')"
QZ=$(body -X POST -H "$JSON" -d '{}' $BASE/api/courses/RS101/quizzes)
QID=$(echo "$QZ" | J ._id)
check "new quiz course" "RS101" "$(echo "$QZ" | J .course)"
check "new quiz defaults" "Unnamed Quiz,20,1,Graded Quiz,Quizzes,false" "$(echo "$QZ" | J '.title+","+v.timeLimit+","+v.howManyAttempts+","+v.quizType+","+v.assignmentGroup+","+v.published')"
QUESTIONS='[{"_id":"s1","type":"Multiple Choice","points":2,"choices":[{"_id":"s1a","text":"Right","correct":true},{"_id":"s1b","text":"Wrong","correct":false}]},{"_id":"s2","type":"True/False","points":1,"correctAnswer":false},{"_id":"s3","type":"Fill in the Blank","points":3,"answers":["rocket"]}]'
UPDATE='{"title":"Smoke quiz","published":true,"questions":'"$QUESTIONS"'}'
check "update quiz sums points" "6" "$(body -X PUT -H "$JSON" -d "$UPDATE" $BASE/api/quizzes/$QID | J .points)"
check "faculty cannot take attempts 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/$QID/attempts)"
PREVIEW=$(body -X POST -H "$JSON" -d '{"answers":[{"question":"s1","answer":"s1a"},{"question":"s2","answer":"false"},{"question":"s3","answer":"  ROCKET "}]}' $BASE/api/quizzes/$QID/preview)
check "preview score" "6/6" "$(echo "$PREVIEW" | J '.score+"/"+v.totalPoints')"

# faculty B (bruce_banner) teaches RS102, not RS101: nick_fury's course and quiz are off limits
body -X POST -H "$JSON" -d '{"username":"bruce_banner","password":"banner123"}' $BASE/api/users/signin > /dev/null
check "other faculty cannot edit course 403" "403" "$(code -X PUT -H "$JSON" -d '{"name":"x"}' $BASE/api/courses/RS101)"
check "other faculty course 403 message" "Not your course" "$(body -X PUT -H "$JSON" -d '{"name":"x"}' $BASE/api/courses/RS101 | J .message)"
check "other faculty cannot delete course 403" "403" "$(code -X DELETE $BASE/api/courses/RS101)"
check "other faculty cannot create quiz 403" "403" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/courses/RS101/quizzes)"
check "other faculty cannot edit quiz 403" "403" "$(code -X PUT -H "$JSON" -d '{"title":"x"}' $BASE/api/quizzes/$QID)"
check "other faculty cannot edit questions 403" "403" "$(code -X PUT -H "$JSON" -d '{"questions":[]}' $BASE/api/quizzes/$QID)"
check "other faculty cannot publish quiz 403" "403" "$(code -X PUT -H "$JSON" -d '{"published":false}' $BASE/api/quizzes/$QID)"
check "other faculty cannot delete quiz 403" "403" "$(code -X DELETE $BASE/api/quizzes/$QID)"
check "other faculty cannot see results 403" "403" "$(code $BASE/api/quizzes/$QID/results)"
check "other faculty cannot preview 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/$QID/preview)"
check "other faculty GET quiz has no answers" "false" "$(body $BASE/api/quizzes/$QID | J '.questions.some(q=>"answers" in q||"correctAnswer" in q||q.choices.some(c=>"correct" in c))')"
check "other faculty GET seed quiz has no answers" "false" "$(body $BASE/api/quizzes/q-rocket-basics | J '.questions.some(q=>JSON.stringify(q).includes("correct"))')"
check "other faculty list has no answers" "false" "$(body $BASE/api/courses/RS101/quizzes | J '.some(q=>JSON.stringify(q).includes("correct"))')"
check "other faculty list hides unpublished" "false" "$(body $BASE/api/courses/RS101/quizzes | J ".some(q=>q._id==='q-propulsion-survey')")"
check "other faculty GET unpublished quiz 404" "404" "$(code $BASE/api/quizzes/q-propulsion-survey)"
check "quiz unchanged by other faculty" "Smoke quiz,true,6" "$(body -X POST -H "$JSON" -d '{"username":"nick_fury","password":"fury123"}' $BASE/api/users/signin > /dev/null; body $BASE/api/quizzes/$QID | J '.title+","+v.published+","+v.points')"
check "preview has correct answer text" "Right" "$(echo "$PREVIEW" | J '.answers[0].correctAnswer')"

body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin > /dev/null
check "student GET new quiz has no answers" "false" "$(body $BASE/api/quizzes/$QID | J '.questions.some(q=>"answers" in q||"correctAnswer" in q||q.choices.some(c=>"correct" in c))')"
check "no attempts yet (preview saved none)" "0" "$(body $BASE/api/quizzes/$QID/attempts/current | J .attemptsUsed)"
ATT=$(body -X POST -H "$JSON" -d '{"answers":[{"question":"s1","answer":"s1a"},{"question":"s2","answer":"false"},{"question":"s3","answer":"  ROCKET "}]}' $BASE/api/quizzes/$QID/attempts)
check "attempt full score" "6/6" "$(echo "$ATT" | J '.score+"/"+v.totalPoints')"
check "attempt number 1" "1" "$(echo "$ATT" | J .attemptNumber)"
check "attempt shows correct answers" "Right" "$(echo "$ATT" | J '.answers[0].correctAnswer')"
check "second attempt on 1-attempt quiz 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/$QID/attempts)"
CUR=$(body $BASE/api/quizzes/$QID/attempts/current)
check "current: attemptsUsed 1" "1" "$(echo "$CUR" | J .attemptsUsed)"
check "current: attemptsAllowed 1" "1" "$(echo "$CUR" | J .attemptsAllowed)"
check "current: lastAttempt score" "6" "$(echo "$CUR" | J .lastAttempt.score)"
check "course attempts list has quiz" "true" "$(body $BASE/api/courses/RS101/attempts/current | J ".some(a=>a.quiz==='$QID'&&a.score===6)")"
check "attempt has questions" "true" "$(echo "$CUR" | J '.lastAttempt.questions.length>0')"
check "attempt questions have answer keys when allowed" "true" "$(echo "$CUR" | J '.lastAttempt.questions.some(q=>JSON.stringify(q).includes("correct"))')"
check "no attempt: no lastAttempt, no questions" "null" "$(body $BASE/api/quizzes/q-rocket-basics/attempts/current | J .lastAttempt)"

body -X POST -H "$JSON" -d '{"username":"nick_fury","password":"fury123"}' $BASE/api/users/signin > /dev/null
check "hide correct answers" "false" "$(body -X PUT -H "$JSON" -d '{"showCorrectAnswers":false}' $BASE/api/quizzes/$QID | J .showCorrectAnswers)"
RES=$(body $BASE/api/quizzes/$QID/results)
check "results: one row per student" "1,iron_man,6,6,1" "$(echo "$RES" | J '.attempts.length+","+v.attempts[0].username+","+v.attempts[0].score+","+v.attempts[0].totalPoints+","+v.attempts[0].attemptNumber')"
check "results: stats" "1,6,6,6" "$(echo "$RES" | J '.stats.count+","+v.stats.average+","+v.stats.highest+","+v.stats.lowest')"
check "results: no password" "false" "$(echo "$RES" | J ';JSON.stringify(v).includes("password")')"
check "results: no attempts gives zeros" "0,0,0,0" "$(body $BASE/api/quizzes/q-propulsion-survey/results | J '.stats.count+","+v.stats.average+","+v.stats.highest+","+v.stats.lowest')"
check "results: missing quiz 404" "404" "$(code $BASE/api/quizzes/nope/results)"
check "set access code" "rocket1" "$(body -X PUT -H "$JSON" -d '{"accessCode":"rocket1"}' $BASE/api/quizzes/$QID | J .accessCode)"
check "faculty keeps accessCode" "rocket1" "$(body $BASE/api/quizzes/$QID | J .accessCode)"
check "faculty list keeps accessCode" "rocket1" "$(body $BASE/api/courses/RS101/quizzes | J ".find(q=>q._id==='$QID').accessCode")"
body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin > /dev/null
check "attempt questions keep text, hide keys when not allowed" "3,false" "$(body $BASE/api/quizzes/$QID/attempts/current | J '.lastAttempt.questions.length+","+v.lastAttempt.questions.some(q=>q.choices.some(c=>"correct" in c)||"correctAnswer" in q||"answers" in q)')"
check "results: student 403" "403" "$(code $BASE/api/quizzes/$QID/results)"
check "results: signed out 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" $BASE/api/quizzes/$QID/results)"
check "student quiz has no accessCode" "false" "$(body $BASE/api/quizzes/$QID | J '.accessCode!==undefined||JSON.stringify(v).includes("rocket1")')"
check "student quiz requiresAccessCode" "true" "$(body $BASE/api/quizzes/$QID | J .requiresAccessCode)"
check "student list has no accessCode" "false" "$(body $BASE/api/courses/RS101/quizzes | J '.some(q=>JSON.stringify(q).includes("rocket1"))')"
check "quiz without code requiresAccessCode false" "false" "$(body $BASE/api/quizzes/q-rocket-basics | J .requiresAccessCode)"
check "coded quiz: student gets no questions" "0" "$(body $BASE/api/quizzes/$QID | J .questions.length)"
check "coded quiz: student gets questionCount" "true" "$(body $BASE/api/quizzes/$QID | J '.questionCount>0')"
check "coded quiz: list gets no questions" "0" "$(body $BASE/api/courses/RS101/quizzes | J ".find(q=>q._id==='$QID').questions.length")"
check "coded quiz: list gets questionCount" "true" "$(body $BASE/api/courses/RS101/quizzes | J ".find(q=>q._id==='$QID').questionCount>0")"
check "quiz without code: student gets questions" "true" "$(body $BASE/api/quizzes/q-rocket-basics | J '.questions.length>0&&v.questionCount===v.questions.length')"
check "access wrong code 403" "403" "$(code -X POST -H "$JSON" -d '{"accessCode":"nope"}' $BASE/api/quizzes/$QID/access)"
check "access no code 403" "403" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/quizzes/$QID/access)"
check "access right code 200" "200" "$(code -X POST -H "$JSON" -d '{"accessCode":"rocket1"}' $BASE/api/quizzes/$QID/access)"
check "access right code body" "true" "$(body -X POST -H "$JSON" -d '{"accessCode":"rocket1"}' $BASE/api/quizzes/$QID/access | J .ok)"
check "access right code returns questions" "true" "$(body -X POST -H "$JSON" -d '{"accessCode":"rocket1"}' $BASE/api/quizzes/$QID/access | J '.quiz.questions.length>0&&v.quiz.questions.length===v.quiz.questionCount')"
check "access quiz has no answer keys or code" "false" "$(body -X POST -H "$JSON" -d '{"accessCode":"rocket1"}' $BASE/api/quizzes/$QID/access | J '.quiz.accessCode!==undefined||JSON.stringify(v.quiz.questions).includes("correct")')"
check "access quiz without code 200" "200" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/quizzes/q-rocket-basics/access)"
check "access unpublished quiz 404" "404" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/quizzes/q-propulsion-survey/access)"
check "access signed out 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d '{}' $BASE/api/quizzes/$QID/access)"
body -X POST -H "$JSON" -d '{"username":"nick_fury","password":"fury123"}' $BASE/api/users/signin > /dev/null
check "delete quiz" "200" "$(code -X DELETE $BASE/api/quizzes/$QID)"
check "deleted quiz 404" "404" "$(code $BASE/api/quizzes/$QID)"
body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin > /dev/null
check "deleted quiz attempts gone" "false" "$(body $BASE/api/courses/RS101/attempts/current | J ".some(a=>a.quiz==='$QID')")"
code -X POST $BASE/api/users/signout > /dev/null

echo "-- round 6: hardening (FIX- records only, all removed at the end)"
NOQ='-s -o /dev/null -w %{http_code}'
signin() { body -X POST -H "$JSON" -d "{\"username\":\"$1\",\"password\":\"$2\"}" $BASE/api/users/signin > /dev/null; }
# S1: objects instead of text must not reach the database filter
check "S1 signin object password 400" "400" "$(code -X POST -H "$JSON" -d '{"username":"iron_man","password":{"$ne":""}}' $BASE/api/users/signin)"
check "S1 signin object username 400" "400" "$(code -X POST -H "$JSON" -d '{"username":{"$ne":""},"password":{"$ne":""}}' $BASE/api/users/signin)"
check "S1 signup object 400" "400" "$(code -X POST -H "$JSON" -d '{"username":{"$ne":""},"password":"pw"}' $BASE/api/users/signup)"
check "S1 signin as nobody after payload 401" "401" "$(code -X POST $BASE/api/users/profile)"
signin iron_man stark123
check "S1 users filter list 400" "400" "$(code "$BASE/api/users?role=a&role=b")"
# S7: JSON for unknown routes, bad JSON and wrong content type
check "S7 unknown route 404 JSON" "Not found" "$(body $BASE/api/nothing | J .message)"
check "S7 bad JSON 400" "400" "$(code -X POST -H "$JSON" -d '{bad' $BASE/api/users/signin)"
check "S7 bad JSON has no path" "false" "$(body -X POST -H "$JSON" -d '{bad' $BASE/api/users/signin | J ';/Users|node_modules| at /.test(JSON.stringify(v))')"
check "S7 text body on signin 400" "400" "$(code -X POST -H 'Content-Type: text/plain' -d 'x' $BASE/api/users/signin)"
# S2: enroll and unenroll need the right caller
check "S2 anonymous enroll 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X POST $BASE/api/users/123/courses/RS102)"
check "S2 anonymous unenroll 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X DELETE $BASE/api/users/123/courses/RS101)"
FIXSLOGIN="{\"username\":\"FIX-s$N\",\"password\":\"pw\"}"
FIXS=$(body -X POST -H "$JSON" -d "{\"username\":\"FIX-s$N\",\"password\":\"pw\"}" $BASE/api/users/signup)
FIXSID=$(echo "$FIXS" | J ._id)
check "S2 student enrolls other user 403" "403" "$(code -X POST $BASE/api/users/123/courses/RS102)"
check "S2 student unenrolls other user 403" "403" "$(code -X DELETE $BASE/api/users/123/courses/RS101)"
check "S2 enroll unknown user 404" "404" "$(code -X POST $BASE/api/users/nope/courses/RS101)"
check "S2 enroll unknown course 404" "404" "$(code -X POST $BASE/api/users/$FIXSID/courses/nope)"
check "S2 iron_man still in RS101" "true" "$(body $BASE/api/courses/RS101/users | J ".some(u=>u._id==='123')")"
# SQ1: a student who is not enrolled cannot read quizzes or take attempts
check "SQ1 not enrolled: list 403" "403" "$(code $BASE/api/courses/RS101/quizzes)"
check "SQ1 not enrolled: read 403" "403" "$(code $BASE/api/quizzes/q-rocket-basics)"
check "SQ1 not enrolled: access 403" "403" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/quizzes/q-rocket-basics/access)"
check "SQ1 not enrolled: attempt 403" "403" "$(code -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/q-rocket-basics/attempts)"
check "SQ1 not enrolled: attempts/current 403" "403" "$(code $BASE/api/quizzes/q-rocket-basics/attempts/current)"
check "SQ1 not enrolled: message" "Not enrolled in this course" "$(body $BASE/api/quizzes/q-rocket-basics | J .message)"
signin dark_knight wayne123
check "SQ1 dark_knight (enrolled) list 200" "200" "$(code $BASE/api/courses/RS101/quizzes)"
check "SQ1 dark_knight (enrolled) read 200" "200" "$(code $BASE/api/quizzes/q-rocket-basics)"
signin bruce_banner banner123
check "SQ1 other faculty is exempt: list 200" "200" "$(code $BASE/api/courses/RS101/quizzes)"
check "SQ1 other faculty is exempt: read 200" "200" "$(code $BASE/api/quizzes/q-rocket-basics)"

# FIX course with a quiz that allows 3 attempts
signin nick_fury fury123
FIXC=$(body -X POST -H "$JSON" -d '{"name":"FIX-course","number":"FX1"}' $BASE/api/users/current/courses | J ._id)
check "S15 POST /api/courses with no name 400" "400" "$(code -X POST -H "$JSON" -d '{}' $BASE/api/courses)"
check "S17 module on unknown course 404" "404" "$(code -X POST -H "$JSON" -d '{"name":"x"}' $BASE/api/courses/nope/modules)"
check "S17 assignment on unknown course 404" "404" "$(code -X POST -H "$JSON" -d '{"title":"x"}' $BASE/api/courses/nope/assignments)"
body -X POST -H "$JSON" -d '{"name":"FIX-module"}' $BASE/api/courses/$FIXC/modules > /dev/null
body -X POST -H "$JSON" -d '{"title":"FIX-assignment"}' $BASE/api/courses/$FIXC/assignments > /dev/null
FIXQ=$(body -X POST -H "$JSON" -d '{"title":"FIX-quiz"}' $BASE/api/courses/$FIXC/quizzes | J ._id)
FIXQUESTIONS='[{"_id":"f1","type":"Multiple Choice","points":2,"choices":[{"_id":"f1a","text":"Right","correct":true},{"_id":"f1b","text":"Wrong","correct":false}]},{"_id":"f2","type":"True/False","points":1,"correctAnswer":false}]'
check "S9 PUT with questions sets points" "3" "$(body -X PUT -H "$JSON" -d '{"published":true,"multipleAttempts":true,"howManyAttempts":3,"questions":'"$FIXQUESTIONS"'}' $BASE/api/quizzes/$FIXQ | J .points)"
check "S9 PUT without questions keeps points" "3" "$(body -X PUT -H "$JSON" -d '{"description":"kept"}' $BASE/api/quizzes/$FIXQ | J .points)"
check "S9 PUT points without questions ignored" "3" "$(body -X PUT -H "$JSON" -d '{"points":99}' $BASE/api/quizzes/$FIXQ | J .points)"
check "S8 empty title 400" "400" "$(code -X PUT -H "$JSON" -d '{"title":""}' $BASE/api/quizzes/$FIXQ)"
check "S8 negative time limit 400" "400" "$(code -X PUT -H "$JSON" -d '{"timeLimit":-1}' $BASE/api/quizzes/$FIXQ)"
check "S8 negative question points 400" "400" "$(code -X PUT -H "$JSON" -d '{"questions":[{"_id":"n1","points":-5}]}' $BASE/api/quizzes/$FIXQ)"
check "S20 zero attempts 400" "400" "$(code -X PUT -H "$JSON" -d '{"howManyAttempts":0}' $BASE/api/quizzes/$FIXQ)"
check "S8 bad PUT left quiz alone" "FIX-quiz,3" "$(body $BASE/api/quizzes/$FIXQ | J '.title+","+v.points')"
check "S18 preview answers as text does not crash" "0/3" "$(body -X POST -H "$JSON" -d '{"answers":"x"}' $BASE/api/quizzes/$FIXQ/preview | J '.score+"/"+v.totalPoints')"
# the FIX course accepts students that join it
signin iron_man stark123
check "iron_man joins FIX course" "200" "$(code -X POST $BASE/api/users/123/courses/$FIXC)"
# CQ1: attempt 1 gets 3/3, attempt 2 gets 0/3; best is 3
A1=$(body -X POST -H "$JSON" -d '{"answers":[{"question":"f1","answer":"f1a"},{"question":"f2","answer":"false"}]}' $BASE/api/quizzes/$FIXQ/attempts)
check "CQ1 attempt 1 score" "3/3" "$(echo "$A1" | J '.score+"/"+v.totalPoints')"
body -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/$FIXQ/attempts > /dev/null
CUR=$(body $BASE/api/quizzes/$FIXQ/attempts/current)
check "CQ1 current: last attempt is the weak one" "0" "$(echo "$CUR" | J .lastAttempt.score)"
check "CQ1 current: highestScore/highestTotal" "3,3" "$(echo "$CUR" | J '.highestScore+","+v.highestTotal')"
check "CQ1 current: attemptsUsed" "2" "$(echo "$CUR" | J .attemptsUsed)"
check "CQ1 no attempts: highestScore null" "null" "$(body $BASE/api/quizzes/q-rocket-basics/attempts/current | J .highestScore)"
check "CQ1 course list has highestScore" "3" "$(body $BASE/api/courses/$FIXC/attempts/current | J ".find(a=>a.quiz==='$FIXQ').highestScore")"
body -X POST -H "$JSON" -d "$FIXSLOGIN" $BASE/api/users/signin > /dev/null
check "SQ1 FIX-s student cannot read FIX quiz" "403" "$(code $BASE/api/quizzes/$FIXQ)"
# dark_knight joins and gets 1/3 once
signin dark_knight wayne123
code -X POST $BASE/api/users/234/courses/$FIXC > /dev/null
body -X POST -H "$JSON" -d '{"answers":[{"question":"f1","answer":"f1b"},{"question":"f2","answer":"false"}]}' $BASE/api/quizzes/$FIXQ/attempts > /dev/null
signin nick_fury fury123
RES=$(body $BASE/api/quizzes/$FIXQ/results)
check "CQ1 results: one row per student" "2" "$(echo "$RES" | J .attempts.length)"
check "CQ1 results: stats use best attempt" "2,2,3,1" "$(echo "$RES" | J '.stats.count+","+v.stats.average+","+v.stats.highest+","+v.stats.lowest')"
check "CQ1 results: iron_man row shows last attempt and best" "0,3,3" "$(echo "$RES" | J ';(r=>r.score+","+r.highestScore+","+r.highestTotal)(v.attempts.find(a=>a.username==="iron_man"))')"

# S4: 40 parallel submits on a 1-attempt quiz store exactly one attempt
RACEQ=$(body -X POST -H "$JSON" -d '{"title":"FIX-race"}' $BASE/api/courses/$FIXC/quizzes | J ._id)
body -X PUT -H "$JSON" -d '{"published":true,"multipleAttempts":false,"questions":'"$FIXQUESTIONS"'}' $BASE/api/quizzes/$RACEQ > /dev/null
signin iron_man stark123
RACEDIR=$(mktemp -d)
for i in $(seq 1 40); do
  curl -s -o /dev/null -w "%{http_code}\n" -b "$JAR" -X POST -H "$JSON" -d '{"answers":[]}' $BASE/api/quizzes/$RACEQ/attempts > "$RACEDIR/$i" &
done
wait
check "S4 race: exactly one submit accepted" "1" "$(cat $RACEDIR/* | grep -c '^200$')"
check "S4 race: 39 refused with 403" "39" "$(cat $RACEDIR/* | grep -c '^403$')"
check "S4 race: one attempt stored" "1" "$(body $BASE/api/quizzes/$RACEQ/attempts/current | J .attemptsUsed)"
rm -rf "$RACEDIR"

# SQ2: only the author or ADMIN deletes a course; a student can only unenroll
signin nick_fury fury123
check "SQ2 FIX modules exist before delete" "1" "$(body $BASE/api/courses/$FIXC/modules | J .length)"
USERSBEFORE=$(body $BASE/api/courses/$FIXC/users | J .length)
signin dark_knight wayne123
check "SQ2 signed out cannot delete course 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -X DELETE $BASE/api/courses/$FIXC)"
check "SQ2 delete unknown course 404" "404" "$(code -X DELETE $BASE/api/courses/nope)"
body -X POST -H "$JSON" -d "$FIXSLOGIN" $BASE/api/users/signin > /dev/null
check "SQ2 student not enrolled cannot delete 403" "403" "$(code -X DELETE $BASE/api/courses/$FIXC)"
signin dark_knight wayne123
check "SQ2 enrolled student cannot delete course 403" "403" "$(code -X DELETE $BASE/api/courses/$FIXC)"
signin nick_fury fury123
check "SQ2 FIX course still there after student delete" "true" "$(body $BASE/api/courses | J ".some(c=>c._id==='$FIXC')")"
signin dark_knight wayne123
check "SQ2 student unenroll 200" "200" "$(code -X DELETE $BASE/api/users/current/courses/$FIXC)"
signin nick_fury fury123
check "SQ2 course stays for others after unenroll" "true" "$(body $BASE/api/courses | J ".some(c=>c._id==='$FIXC')")"
check "SQ2 only that student left the course" "$((USERSBEFORE - 1))" "$(body $BASE/api/courses/$FIXC/users | J .length)"
signin bruce_banner banner123
check "SQ2 other faculty cannot delete course 403" "403" "$(code -X DELETE $BASE/api/courses/$FIXC)"
signin nick_fury fury123
check "SQ2 author deletes course 200" "200" "$(code -X DELETE $BASE/api/courses/$FIXC)"
check "SQ2 course gone" "false" "$(body $BASE/api/courses | J ".some(c=>c._id==='$FIXC')")"
check "SQ2 enrollments gone" "0" "$(body $BASE/api/courses/$FIXC/users | J .length)"
check "SQ2 modules gone" "0" "$(body $BASE/api/courses/$FIXC/modules | J .length)"
check "SQ2 assignments gone" "0" "$(body $BASE/api/courses/$FIXC/assignments | J .length)"
signin nick_fury fury123
check "SQ2 quizzes gone" "0" "$(body $BASE/api/courses/$FIXC/quizzes | J .length)"
check "SQ2 FIX quiz gone 404" "404" "$(code $BASE/api/quizzes/$FIXQ)"
check "SQ2 race quiz gone 404" "404" "$(code $BASE/api/quizzes/$RACEQ)"
check "SQ2 seed RS101 untouched" "true" "$(body $BASE/api/courses | J ".some(c=>c._id==='RS101')")"

# S5: a deleted user's cookie stops working
GHOST=$(mktemp)
curl -s -o /dev/null -c "$GHOST" -X POST -H "$JSON" -d "{\"username\":\"FIX-g$N\",\"password\":\"pw\"}" $BASE/api/users/signup
check "S5 new user cookie works" "200" "$(curl -s -o /dev/null -w "%{http_code}" -b "$GHOST" -X POST $BASE/api/users/profile)"
GHOSTID=$(curl -s -b "$GHOST" -X POST $BASE/api/users/profile | J ._id)
GHOST2=$(mktemp)
curl -s -o /dev/null -c "$GHOST2" -X POST -H "$JSON" -d "{\"username\":\"FIX-g$N\",\"password\":\"pw\"}" $BASE/api/users/signin
curl -s -o /dev/null -b "$GHOST2" -X DELETE $BASE/api/users/$GHOSTID
check "S5 deleted user's old cookie 401" "401" "$(curl -s -o /dev/null -w "%{http_code}" -b "$GHOST" -X POST $BASE/api/users/profile)"
rm -f "$GHOST" "$GHOST2"
rmuser "FIX-s$N" "$FIXSID"
code -X POST $BASE/api/users/signout > /dev/null

echo "-- lab6 todos"
TID=$(body -X POST -H "$JSON" -d '{"title":"smoke todo"}' $BASE/lab6/todos | J ._id)
check "todo created, default not completed" "false" "$(body $BASE/lab6/todos | J ".find(t=>t._id==='$TID').completed")"
check "todo update" "true" "$(body -X PUT -H "$JSON" -d '{"completed":true}' $BASE/lab6/todos/$TID | J .completed)"
check "todo delete" "200" "$(code -X DELETE $BASE/lab6/todos/$TID)"
check "todo gone" "false" "$(body $BASE/lab6/todos | J ".some(t=>t._id==='$TID')")"

rm -f "$JAR"
echo "passed $pass, failed $fail"
[ $fail -eq 0 ]
