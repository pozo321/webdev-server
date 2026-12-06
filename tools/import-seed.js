// Loads seed/*.json into the database and checks each stored document
// against its seed object. Refuses to touch a collection that already
// has documents, unless you pass --reset (which empties it first).
// Run from the server folder: node tools/import-seed.js [--reset]
import "dotenv/config";
import fs from "fs";
import assert from "assert";
import mongoose from "mongoose";
import UserModel from "../Kambaz/Users/model.js";
import CourseModel from "../Kambaz/Courses/model.js";
import ModuleModel from "../Kambaz/Modules/model.js";
import AssignmentModel from "../Kambaz/Assignments/model.js";
import EnrollmentModel from "../Kambaz/Enrollments/model.js";
import QuizModel from "../Kambaz/Quizzes/model.js";
import AttemptModel from "../Kambaz/Attempts/model.js";

const reset = process.argv.includes("--reset");
const uri =
  process.env.DATABASE_CONNECTION_STRING || "mongodb://127.0.0.1:27017/kambaz_quizzes";
const collections = [
  ["users", UserModel],
  ["courses", CourseModel],
  ["modules", ModuleModel],
  ["assignments", AssignmentModel],
  ["enrollments", EnrollmentModel],
  ["quizzes", QuizModel],
];

await mongoose.connect(uri);
if (reset) {
  await AttemptModel.deleteMany({}); // attempts have no seed file
}
console.log(`connected to database "${mongoose.connection.name}"`);
for (const [name, model] of collections) {
  const seed = JSON.parse(fs.readFileSync(`seed/${name}.json`, "utf8"));
  if (reset) {
    await model.deleteMany({});
  } else if ((await model.countDocuments()) > 0) {
    console.log(`${name}: not empty, skipped (use --reset to replace)`);
    continue;
  }
  await model.insertMany(seed);
  // every field of a seed object must be stored unchanged (strict mode
  // drops fields the schema does not declare, so this catches missing
  // fields; defaults the schema adds, like enrollment status, are fine)
  for (const expected of seed) {
    const stored = JSON.parse(
      JSON.stringify((await model.findById(expected._id)).toObject()),
    );
    for (const key of Object.keys(expected)) {
      assert.deepStrictEqual(
        stored[key],
        expected[key],
        `${name} ${expected._id}: field "${key}" differs from the seed`,
      );
    }
  }
  console.log(`${name}: ${seed.length} imported and matched`);
}
await mongoose.disconnect();
