// One-off: turn the in-memory seed arrays into JSON files for Compass import.
// Run from the server folder: node tools/export-seed.js
import fs from "fs";
import db from "../Kambaz/Database/index.js";

fs.mkdirSync("seed", { recursive: true });
for (const name of ["users", "courses", "modules", "assignments", "enrollments"]) {
  fs.writeFileSync(`seed/${name}.json`, JSON.stringify(db[name], null, 2) + "\n");
  console.log(`seed/${name}.json: ${db[name].length} documents`);
}
