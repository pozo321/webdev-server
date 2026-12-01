# webdev-server

Node.js Express server for CS4550 Kambaz. It serves the Lab 5 routes, the Lab 6 routes (`/lab6/status`, `/lab6/todos`) and the Kambaz REST API (users, courses, modules, assignments, enrollments). Data is stored in MongoDB through Mongoose.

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
DATABASE_CONNECTION_STRING=mongodb://127.0.0.1:27017/kambaz
SERVER_ENV=development
CLIENT_URL=http://localhost:3000
SERVER_URL=http://localhost:4000
SESSION_SECRET=super secret session phrase
```

If `DATABASE_CONNECTION_STRING` is missing the server falls back to `mongodb://127.0.0.1:27017/kambaz`. Open http://localhost:4000/lab6/status to see whether the database is connected.

## Seed data

The starting data lives in `Kambaz/Database/*.js`. `seed/*.json` holds the same data as JSON files (users, courses, modules, assignments, enrollments), ready to import with MongoDB Compass (or run `node tools/import-seed.js`, add `--reset` to replace what is there): open the `kambaz` database, pick a collection, then Add Data, Import JSON or CSV file.

Two small scripts in `tools/`:

```
node tools/export-seed.js        # rewrites seed/*.json from Kambaz/Database
node tools/import-seed.js        # loads seed/*.json into the database and checks every field
node tools/import-seed.js --reset   # same, after emptying the five collections
```

`import-seed.js` skips a collection that already has documents unless you pass `--reset`.

## Deploy on Render

Set these environment variables on the Render Web Service (build command `npm install`, start command `npm start`):

```
DATABASE_CONNECTION_STRING=<your MongoDB Atlas connection string, ending in /kambaz>
SERVER_ENV=production
CLIENT_URL=https://<your-vercel-a6-branch-host>
SERVER_URL=<your-render-host>.onrender.com
SESSION_SECRET=<any long random phrase>
```

`CLIENT_URL` is the exact origin of the client, with no trailing slash. `SERVER_URL` is only the host name, with no `https://`, because it becomes the session cookie domain. In Atlas, allow the Render service to connect (Network Access) and import the five `seed/*.json` files into the `kambaz` database.
