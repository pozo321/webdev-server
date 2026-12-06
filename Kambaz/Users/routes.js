import UsersDao from "./dao.js";
import CoursesDao from "../Courses/dao.js";
import EnrollmentsDao from "../Enrollments/dao.js";
import AttemptsDao from "../Attempts/dao.js";
import { isFaculty, canManageCourse } from "../roles.js";

export default function UserRoutes(app) {
  const dao = UsersDao();
  const coursesDao = CoursesDao();
  const enrollmentsDao = EnrollmentsDao();
  const attemptsDao = AttemptsDao();

  // A username or password must be plain text. An object like {"$ne": ""} would reach the Mongo filter.
  const isText = (value) => typeof value === "string";

  const signin = async (req, res) => {
    const { username, password } = req.body;
    if (!isText(username) || !isText(password)) {
      res.status(400).json({ message: "Username and password must be text" });
      return;
    }
    const currentUser = await dao.findUserByCredentials(username, password);
    if (currentUser) {
      req.session["currentUser"] = currentUser;
      res.json(currentUser);
    } else {
      res.status(401).json({ message: "Unable to login. Try again later." });
    }
  };
  const signup = async (req, res) => {
    if (!isText(req.body.username) || !isText(req.body.password)) {
      res.status(400).json({ message: "Username and password must be text" });
      return;
    }
    const user = await dao.findUserByUsername(req.body.username);
    if (user) {
      res.status(400).json({ message: "Username already in use" });
      return;
    }
    // Signing up as FACULTY needs the faculty code. ADMIN cannot sign up.
    const { facultyCode, ...newUser } = req.body;
    let role = "STUDENT";
    if (req.body.role === "FACULTY") {
      if (!process.env.FACULTY_CODE || facultyCode !== process.env.FACULTY_CODE) {
        res.status(403).json({ message: "Invalid faculty code" });
        return;
      }
      role = "FACULTY";
    }
    const currentUser = await dao.createUser({ ...newUser, role });
    req.session["currentUser"] = currentUser;
    res.json(currentUser);
  };
  const profile = (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    res.json(currentUser);
  };
  const signout = (req, res) => {
    req.session.destroy();
    res.sendStatus(200);
  };

  const findAllUsers = async (req, res) => {
    if (!req.session["currentUser"]) {
      res.sendStatus(401);
      return;
    }
    const { role, name } = req.query;
    if ((role && !isText(role)) || (name && !isText(name))) {
      res.status(400).json({ message: "role and name must be text" });
      return;
    }
    if (role) {
      const users = await dao.findUsersByRole(role);
      res.json(users);
      return;
    }
    if (name) {
      const users = await dao.findUsersByPartialName(name);
      res.json(users);
      return;
    }
    const users = await dao.findAllUsers();
    res.json(users);
  };
  const findUserById = async (req, res) => {
    if (!req.session["currentUser"]) {
      res.sendStatus(401);
      return;
    }
    const user = await dao.findUserById(req.params.userId);
    if (!user) {
      res.sendStatus(404);
      return;
    }
    res.json(user);
  };
  const isAdmin = (req) => req.session["currentUser"]?.role === "ADMIN";
  const createUser = async (req, res) => {
    // Signed-out visitors use signup. Only an admin can choose a role.
    if (!req.session["currentUser"]) {
      res.sendStatus(401);
      return;
    }
    if (!isText(req.body.username) || !isText(req.body.password)) {
      res.status(400).json({ message: "Username and password must be text" });
      return;
    }
    if (await dao.findUserByUsername(req.body.username)) {
      res.status(409).json({ message: "Username already in use" });
      return;
    }
    const role = isAdmin(req) ? req.body.role : "STUDENT";
    const user = await dao.createUser({ ...req.body, role });
    res.json(user);
  };
  // Signed-in user who is that user or an admin. Otherwise sends 401 or 403.
  const checkSelfOrAdmin = (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return false;
    }
    if (currentUser._id !== req.params.userId && currentUser.role !== "ADMIN") {
      res.status(403).json({ message: "Not your account" });
      return false;
    }
    return true;
  };
  const deleteUser = async (req, res) => {
    if (!checkSelfOrAdmin(req, res)) {
      return;
    }
    const { userId } = req.params;
    const status = await dao.deleteUser(userId);
    await enrollmentsDao.unenrollUserFromAllCourses(userId);
    await attemptsDao.deleteAttemptsForUser(userId);
    if (req.session["currentUser"]._id === userId) {
      req.session.destroy();
    }
    res.json(status);
  };
  const updateUser = async (req, res) => {
    if (!checkSelfOrAdmin(req, res)) {
      return;
    }
    const { userId } = req.params;
    // Only an admin can change a role.
    const { role, ...otherUpdates } = req.body;
    const userUpdates = isAdmin(req) ? { ...req.body } : otherUpdates;
    delete userUpdates._id;
    // a blank or missing password keeps the old one
    if (!userUpdates.password) {
      delete userUpdates.password;
    }
    if (userUpdates.password !== undefined && !isText(userUpdates.password)) {
      res.status(400).json({ message: "Password must be text" });
      return;
    }
    if (userUpdates.username !== undefined) {
      if (!isText(userUpdates.username)) {
        res.status(400).json({ message: "Username must be text" });
        return;
      }
      const taken = await dao.findUserByUsername(userUpdates.username);
      if (taken && taken._id !== userId) {
        res.status(409).json({ message: "Username already in use" });
        return;
      }
    }
    await dao.updateUser(userId, userUpdates);
    const updatedUser = await dao.findUserById(userId);
    if (!updatedUser) {
      res.sendStatus(404);
      return;
    }
    const currentUser = req.session["currentUser"];
    if (currentUser && currentUser._id === userId) {
      req.session["currentUser"] = updatedUser;
    }
    res.json(updatedUser);
  };

  const findCoursesForEnrolledUser = async (req, res) => {
    let { userId } = req.params;
    if (userId === "current") {
      const currentUser = req.session["currentUser"];
      if (!currentUser) {
        res.sendStatus(401);
        return;
      }
      userId = currentUser._id;
    }
    const user = await dao.findUserById(userId);
    if (user && isFaculty(user)) {
      const courses = await coursesDao.findCoursesByAuthor(userId);
      res.json(courses);
      return;
    }
    const courses = await enrollmentsDao.findCoursesForUser(userId);
    res.json(courses);
  };
  const createCourse = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    if (!isFaculty(currentUser)) {
      res.status(403).json({ message: "Faculty only" });
      return;
    }
    const course = { ...req.body, author: currentUser._id };
    const newCourse = await coursesDao.createCourse(course);
    await enrollmentsDao.enrollUserInCourse(currentUser._id, newCourse._id);
    res.json(newCourse);
  };
  // Enroll and unenroll: signed in, and the user themself, an admin, or the course author.
  // Sends the error and returns null when not allowed; otherwise returns the user and course ids.
  const checkEnrollAccess = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return null;
    }
    const { courseId } = req.params;
    const userId = req.params.userId === "current" ? currentUser._id : req.params.userId;
    const user = await dao.findUserById(userId);
    const course = await coursesDao.findCourseById(courseId);
    if (!user || !course) {
      res.status(404).json({ message: "User or course not found" });
      return null;
    }
    if (currentUser._id !== userId && !canManageCourse(currentUser, course)) {
      res.status(403).json({ message: "Not allowed" });
      return null;
    }
    return { user, course };
  };
  const enrollUserInCourse = async (req, res) => {
    const found = await checkEnrollAccess(req, res);
    if (!found) {
      return;
    }
    const { user, course } = found;
    // A FACULTY user can only join a course they author. ADMIN and students are not checked here.
    if (user.role === "FACULTY" && !canManageCourse(user, course)) {
      res.status(403).json({ message: "Not your course" });
      return;
    }
    await enrollmentsDao.enrollUserInCourse(user._id, course._id);
    res.sendStatus(200);
  };
  const unenrollUserFromCourse = async (req, res) => {
    const found = await checkEnrollAccess(req, res);
    if (!found) {
      return;
    }
    await enrollmentsDao.unenrollUserFromCourse(found.user._id, found.course._id);
    res.sendStatus(200);
  };

  app.post("/api/users/signin", signin);
  app.post("/api/users/signup", signup);
  app.post("/api/users/profile", profile);
  app.post("/api/users/signout", signout);
  app.get("/api/users", findAllUsers);
  app.post("/api/users", createUser);
  app.get("/api/users/:userId", findUserById);
  app.put("/api/users/:userId", updateUser);
  app.delete("/api/users/:userId", deleteUser);
  app.get("/api/users/:userId/courses", findCoursesForEnrolledUser);
  app.post("/api/users/current/courses", createCourse);
  app.post("/api/users/:userId/courses/:courseId", enrollUserInCourse);
  app.delete("/api/users/:userId/courses/:courseId", unenrollUserFromCourse);
}
