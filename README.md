# webdev-server (Kambaz Quizzes)

Node.js Express server for the CS4550 final project, Kambaz Quizzes. It serves the Lab 5 routes, the Lab 6 routes (`/lab6/status`, `/lab6/todos`) and the Kambaz REST API (users, courses, modules, assignments, enrollments, quizzes, attempts). Data is stored in MongoDB through Mongoose.

## Roles

`FACULTY` and `ADMIN` are faculty. A `FACULTY` user can only enroll in a course they author (`POST /api/users/:userId/courses/:courseId` gives 403 `Not your course` otherwise). Students and ADMIN are not checked. Every other role is a student. Signup gives `STUDENT`. Signup as `FACULTY` needs `"facultyCode"` in the body to equal the `FACULTY_CODE` environment variable, otherwise 403 `{"message": "Invalid faculty code"}`. `ADMIN` cannot sign up, and only an `ADMIN` can change a user's role. Faculty see the courses they authored; students see the courses they are enrolled in. A faculty user manages only the courses they author (`canManageCourse` in `Kambaz/roles.js`; `ADMIN` manages all): editing or deleting the course and creating, editing, deleting, previewing quizzes in it. Other faculty get 403 `{"message": "Not your course"}`. Taking a quiz is students only.

## Passwords

No user JSON ever has `password` (signin, signup, profile, users list, course users, create and update responses): the user schema drops it in `toJSON` (`Kambaz/Users/schema.js`). `GET /api/users` and `GET /api/courses/:cid/users` need a signed-in user (401 otherwise). `PUT /api/users/:userId` with a blank or missing `password` keeps the old password. Signin still compares the stored password.

## Input and access rules

- Username, password and the user list filters must be text; objects give 400 (stops NoSQL injection through signin).
- `POST/DELETE /api/users/:userId/courses/:courseId` need a signed-in user: the user themself or someone who manages the course (401, 403, 404 unknown user or course). A student removes a course from their own dashboard with `DELETE /api/users/:userId/courses/:courseId` (own enrollment only); the course stays for everyone else.
- `POST /api/users` needs a signed-in user (signed out uses signup 401) and gives STUDENT unless an ADMIN picks a role; a taken username gives 409.
- `DELETE /api/courses/:courseId`: only the author or an ADMIN (403 `Not allowed` for anyone else, including enrolled students). It also removes the course's enrollments, modules, assignments, quizzes and attempts.
- A user deleted from the database is signed out on the next request (401). Deleting a user removes their enrollments and attempts.
- Unknown routes give JSON 404 `{message: "Not found"}`; bad JSON or invalid data gives 400 `{message: "Bad request"}`; other errors give 500 `{message: "Server error"}`. No stack traces.
- Quiz `PUT` checks the schema: non-empty `title`, `points`/`timeLimit` at least 0, `howManyAttempts` at least 1, question `points` at least 0. `points` is only recalculated when `questions` is sent.
- Not done on purpose: passwords are stored as plain text (no hashing package allowed), modules and assignments reads have no sign-in check, no rate limit.

## Quiz routes

All need a signed-in user (401 if not). 403 means the role may not do it, or the faculty user does not author the quiz's course. 404 means no such quiz.

| Route | Who | What |
|---|---|---|
| `GET /api/courses/:courseId/quizzes` | all | Course author or ADMIN: every quiz with answers and `accessCode`. Everyone else: published only, answers hidden, no `accessCode`. Each quiz has `requiresAccessCode` and `questionCount`. When it has a code, `questions` is `[]` until the student enters the code |
| `POST /api/courses/:courseId/quizzes` | faculty | Create a quiz (defaults fill in) |
| `GET /api/quizzes/:quizId` | all | One quiz, same rules as the list |
| `PUT /api/quizzes/:quizId` | faculty | Update quiz; `points` is the sum of question points |
| `DELETE /api/quizzes/:quizId` | faculty | Delete quiz and its attempts |
| `POST /api/quizzes/:quizId/preview` | faculty | Grade `{answers}` without saving |
| `POST /api/quizzes/:quizId/access` | signed in | `{accessCode}`: 200 `{ok: true, quiz}` if it matches (or the quiz has no code), else 403. `quiz` has the questions, without answer keys or `accessCode`. 404 if unpublished |
| `POST /api/quizzes/:quizId/attempts` | student | Submit `{answers: [{question, answer}]}`; graded on the server |
| `GET /api/quizzes/:quizId/attempts/current` | student | `{attemptsAllowed, attemptsUsed, lastAttempt, highestScore, highestTotal}`. `highestScore` and `highestTotal` are the best attempt (most points); both `null` with no attempt. `lastAttempt.questions` holds the quiz questions (the only way a student gets them for a coded quiz); answer keys only if `showCorrectAnswers`. `lastAttempt` is `null` with no attempt. 403 `Not enrolled in this course` if the student is not enrolled; 404 if the quiz is unpublished |
| `GET /api/quizzes/:quizId/results` | course author or ADMIN | `{attempts, stats}`. `attempts` has one row per student (their last attempt): `userId, username, firstName, lastName, attemptNumber, score, totalPoints, submittedAt, highestScore, highestTotal` (the last two are that student's best attempt). `stats` is `{count, average, highest, lowest}` over each student's best score (average rounded to 1 decimal, zeros when nobody attempted). 401 signed out, 403 `{message: "Not your course"}`, 404 missing quiz |
| `GET /api/courses/:courseId/attempts/current` | student | One row per quiz with an attempt: `{quiz, score, totalPoints, attemptNumber, submittedAt, highestScore, highestTotal}` (last attempt plus best) |

Quizzes are only readable by students enrolled in the course (list, read, `/access`, attempts all give 403 `{message: "Not enrolled in this course"}` otherwise). Course authors, other faculty and ADMIN are not checked. A unique index on `{quiz, user, attemptNumber}` stops parallel submits from using more attempts than allowed (the loser gets 403 `No attempts left`).

An attempt is refused (403) when the quiz is unpublished, not open yet, closed, the access code is wrong, or no attempts are left.

## Run locally

1. Start MongoDB on your machine (it listens on `127.0.0.1:27017`). With Homebrew: `mongod --dbpath ./mongo-data` (create the folder first; it is gitignored).
2. Copy `.env.example` to `.env` and fill it in (see below).
3. Load the starting data once (see "Seed data").
4. Start the server:

```
npm install
npm start
```

The server listens on http://localhost:4000. `npm run dev` restarts it on file changes.

Local `.env`:

```
DATABASE_CONNECTION_STRING=mongodb://127.0.0.1:27017/kambaz_quizzes
SERVER_ENV=development
CLIENT_URL=http://localhost:3000
SERVER_URL=http://localhost:4000
SESSION_SECRET=super secret session phrase
FACULTY_CODE=kambaz-faculty-2026
```

If `DATABASE_CONNECTION_STRING` is missing the server falls back to `mongodb://127.0.0.1:27017/kambaz_quizzes`. Open http://localhost:4000/lab6/status to see whether the database is connected.

## Seed data

The starting data lives in `Kambaz/Database/*.js`. `seed/*.json` holds the same data as JSON files (users, courses, modules, assignments, enrollments, quizzes), ready to import with MongoDB Compass (or run `node tools/import-seed.js`, add `--reset` to replace what is there): open the `kambaz_quizzes` database, pick a collection, then Add Data, Import JSON or CSV file.

Two small scripts in `tools/`:

```
node tools/export-seed.js        # rewrites seed/*.json from Kambaz/Database
node tools/import-seed.js        # loads seed/*.json into the database and checks every field
node tools/import-seed.js --reset   # same, after emptying the collections (attempts too)
```

Test everything with the server running and the database seeded (245 checks, it cleans up after itself):

```
bash tools/smoke-test.sh
```

`import-seed.js` skips a collection that already has documents unless you pass `--reset`.

## Deploy on Render

Set these environment variables on the Render Web Service (build command `npm install`, start command `npm start`):

```
DATABASE_CONNECTION_STRING=<your MongoDB Atlas connection string, ending in /kambaz_quizzes>
SERVER_ENV=production
CLIENT_URL=https://<your-vercel-a6-branch-host>
SERVER_URL=<your-render-host>.onrender.com
SESSION_SECRET=<any long random phrase>
```

`CLIENT_URL` is the exact origin of the client, with no trailing slash. `SERVER_URL` is only the host name, with no `https://`, because it becomes the session cookie domain. In Atlas, allow the Render service to connect (Network Access) and import the `seed/*.json` files into the `kambaz_quizzes` database.
