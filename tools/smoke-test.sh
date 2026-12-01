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
check "signin" "iron_man" "$(body -X POST -H "$JSON" -d '{"username":"iron_man","password":"stark123"}' $BASE/api/users/signin | J .username)"
check "profile" "iron_man" "$(body -X POST $BASE/api/users/profile | J .username)"
check "signup duplicate 400" "400" "$(code -X POST -H "$JSON" -d '{"username":"iron_man","password":"x"}' $BASE/api/users/signup)"
check "signup duplicate message" "Username already in use" "$(body -X POST -H "$JSON" -d '{"username":"iron_man","password":"x"}' $BASE/api/users/signup | J .message)"
check "my courses (iron_man)" "true" "$(body $BASE/api/users/current/courses | J '.length>0')"
check "my courses are course objects" "true" "$(body $BASE/api/users/current/courses | J '[0].name!==undefined&&v[0]._id!==undefined')"
check "list users" "9" "$(body $BASE/api/users | J .length)"
check "filter role" "true" "$(body "$BASE/api/users?role=FACULTY" | J '.length>0&&v.every(u=>u.role==="FACULTY")')"
check "filter name" "true" "$(body "$BASE/api/users?name=sta" | J '.some(u=>u.lastName==="Stark")')"
check "get user" "iron_man" "$(body $BASE/api/users/123 | J .username)"
check "get missing user 404" "404" "$(code $BASE/api/users/nope)"
NEWID=$(body -X POST -H "$JSON" -d "{\"username\":\"smoke$N\",\"password\":\"pw\",\"firstName\":\"Smoke\",\"lastName\":\"Test\",\"role\":\"STUDENT\"}" $BASE/api/users | J ._id)
check "create user has id" "true" "$([ -n "$NEWID" ] && [ "$NEWID" != "undefined" ] && echo true || echo false)"
check "update user" "Updated" "$(body -X PUT -H "$JSON" -d '{"firstName":"Updated"}' $BASE/api/users/$NEWID | J .firstName)"
check "update keeps other fields" "Test" "$(body $BASE/api/users/$NEWID | J .lastName)"
check "delete user returns removed user" "$NEWID" "$(body -X DELETE $BASE/api/users/$NEWID | J ._id)"
check "deleted user 404" "404" "$(code $BASE/api/users/$NEWID)"
SIGNUP="{\"username\":\"signup$N\",\"password\":\"pw\"}"
check "signup new" "signup$N" "$(body -X POST -H "$JSON" -d "$SIGNUP" $BASE/api/users/signup | J .username)"
SIDNAME=$(body -X POST $BASE/api/users/profile | J .username)
if [ "$SIDNAME" != "signup$N" ]; then
  echo "stop: signed-in user is [$SIDNAME], not the signup test user; seed users would be edited"
  exit 1
fi
SID=$(body -X POST $BASE/api/users/profile | J ._id)
check "profile edit saves" "Edited" "$(body -X PUT -H "$JSON" -d '{"firstName":"Edited"}' $BASE/api/users/$SID | J .firstName)"
check "session reflects edit" "Edited" "$(body -X POST $BASE/api/users/profile | J .firstName)"

echo "-- courses, enrollments (signed in as signup$N)"
CID=$(body -X POST -H "$JSON" -d '{"name":"Smoke course","number":"SM1","credits":3}' $BASE/api/users/current/courses | J ._id)
check "course created, enrolled" "true" "$(body $BASE/api/users/current/courses | J ".some(c=>c._id==='$CID')")"
check "users for course" "$SID" "$(body $BASE/api/courses/$CID/users | J '[0]._id')"
check "update course" "Renamed" "$(body -X PUT -H "$JSON" -d '{"name":"Renamed"}' $BASE/api/courses/$CID | J .name)"
check "unenroll" "200" "$(code -X DELETE $BASE/api/users/current/courses/$CID)"
check "unenrolled" "false" "$(body $BASE/api/users/current/courses | J ".some(c=>c._id==='$CID')")"
check "enroll" "200" "$(code -X POST $BASE/api/users/$SID/courses/$CID)"
check "enroll twice does not crash" "200" "$(code -X POST $BASE/api/users/$SID/courses/$CID)"
check "still one enrollment" "1" "$(body $BASE/api/courses/$CID/users | J .length)"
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
curl -s -o /dev/null -X DELETE $BASE/api/users/$SID

echo "-- lab6 todos"
TID=$(body -X POST -H "$JSON" -d '{"title":"smoke todo"}' $BASE/lab6/todos | J ._id)
check "todo created, default not completed" "false" "$(body $BASE/lab6/todos | J ".find(t=>t._id==='$TID').completed")"
check "todo update" "true" "$(body -X PUT -H "$JSON" -d '{"completed":true}' $BASE/lab6/todos/$TID | J .completed)"
check "todo delete" "200" "$(code -X DELETE $BASE/lab6/todos/$TID)"
check "todo gone" "false" "$(body $BASE/lab6/todos | J ".some(t=>t._id==='$TID')")"

rm -f "$JAR"
echo "passed $pass, failed $fail"
[ $fail -eq 0 ]
