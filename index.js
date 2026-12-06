import "dotenv/config";
import express from "express";
import cors from "cors";
import mongoose from "mongoose";
import session from "express-session";
import Hello from "./Hello.js";
import Lab5 from "./Lab5/index.js";
import Lab6 from "./Lab6/index.js";
import UserRoutes from "./Kambaz/Users/routes.js";
import CourseRoutes from "./Kambaz/Courses/routes.js";
import ModuleRoutes from "./Kambaz/Modules/routes.js";
import AssignmentRoutes from "./Kambaz/Assignments/routes.js";
import QuizRoutes from "./Kambaz/Quizzes/routes.js";
import AttemptRoutes from "./Kambaz/Attempts/routes.js";
import UsersDao from "./Kambaz/Users/dao.js";

mongoose
  .connect(
    process.env.DATABASE_CONNECTION_STRING ||
      "mongodb://127.0.0.1:27017/kambaz_quizzes",
  )
  .catch((error) => console.error("MongoDB connection failed:", error.message));
const app = express();
app.use(cors({
  credentials: true,
  origin: process.env.CLIENT_URL || "http://localhost:3000",
}));
const sessionOptions = {
  secret: process.env.SESSION_SECRET || "kambaz",
  resave: false,
  saveUninitialized: false,
};
if (process.env.SERVER_ENV !== "development") {
  sessionOptions.proxy = true;
  sessionOptions.cookie = {
    sameSite: "none",
    secure: true,
    domain: process.env.SERVER_URL,
  };
}
app.use(session(sessionOptions));
app.use(express.json());
// A request with no body still has an empty body object.
app.use((req, res, next) => {
  req.body ||= {};
  next();
});
// A signed-in user who was deleted is signed out.
const usersDao = UsersDao();
app.use(async (req, res, next) => {
  const currentUser = req.session["currentUser"];
  if (currentUser && !(await usersDao.findUserById(currentUser._id))) {
    delete req.session["currentUser"];
  }
  next();
});
Hello(app);
Lab5(app);
Lab6(app);
UserRoutes(app);
CourseRoutes(app);
ModuleRoutes(app);
AssignmentRoutes(app);
QuizRoutes(app);
AttemptRoutes(app);
// Unknown routes and errors answer in JSON, never with a stack trace.
app.use((req, res) => {
  res.status(404).json({ message: "Not found" });
});
app.use((error, req, res, next) => {
  const badInput = ["ValidationError", "CastError"].includes(error.name);
  const status = badInput ? 400 : error.status || error.statusCode || 500;
  if (status >= 500) {
    console.error(error);
  }
  const message = status >= 500 ? "Server error" : "Bad request";
  res.status(status).json({ message });
});
app.listen(process.env.PORT || 4000);
