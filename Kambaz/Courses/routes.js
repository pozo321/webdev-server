import CoursesDao from "./dao.js";
import EnrollmentsDao from "../Enrollments/dao.js";
import QuizzesDao from "../Quizzes/dao.js";
import AttemptsDao from "../Attempts/dao.js";
import ModulesDao from "../Modules/dao.js";
import AssignmentsDao from "../Assignments/dao.js";
import { isFaculty, canManageCourse } from "../roles.js";

export default function CourseRoutes(app) {
  const dao = CoursesDao();
  const enrollmentsDao = EnrollmentsDao();
  const quizzesDao = QuizzesDao();
  const attemptsDao = AttemptsDao();
  const modulesDao = ModulesDao();
  const assignmentsDao = AssignmentsDao();

  // Returns true when the caller is faculty. Otherwise sends 401 or 403.
  const checkFaculty = (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return false;
    }
    if (!isFaculty(currentUser)) {
      res.status(403).json({ message: "Faculty only" });
      return false;
    }
    return true;
  };

  // Returns the course when the caller manages it. Otherwise sends 401, 404 or 403.
  const findCourseToManage = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return null;
    }
    const course = await dao.findCourseById(req.params.courseId);
    if (!course) {
      res.status(404).json({ message: "Course not found" });
      return null;
    }
    if (!canManageCourse(currentUser, course)) {
      res.status(403).json({ message: "Not your course" });
      return null;
    }
    return course;
  };

  const findAllCourses = async (req, res) => {
    const courses = await dao.findAllCourses();
    res.json(courses);
  };
  const createCourse = async (req, res) => {
    if (!checkFaculty(req, res)) {
      return;
    }
    const author = req.session["currentUser"]._id;
    const course = await dao.createCourse({ ...req.body, author });
    res.json(course);
  };
  // Only the author or an ADMIN can delete a course for everyone. Students unenroll instead.
  const deleteCourse = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const { courseId } = req.params;
    const course = await dao.findCourseById(courseId);
    if (!course) {
      res.status(404).json({ message: "Course not found" });
      return;
    }
    if (!canManageCourse(currentUser, course)) {
      res.status(403).json({ message: "Not allowed" });
      return;
    }
    await enrollmentsDao.unenrollAllUsersFromCourse(courseId);
    await modulesDao.deleteModulesForCourse(courseId);
    await assignmentsDao.deleteAssignmentsForCourse(courseId);
    await attemptsDao.deleteAttemptsForCourse(courseId);
    await quizzesDao.deleteQuizzesForCourse(courseId);
    await dao.deleteCourse(courseId);
    res.sendStatus(200);
  };
  const updateCourse = async (req, res) => {
    const oldCourse = await findCourseToManage(req, res);
    if (!oldCourse) {
      return;
    }
    // The author cannot be changed.
    const courseUpdates = { ...req.body, author: oldCourse.author };
    const course = await dao.updateCourse(req.params.courseId, courseUpdates);
    res.json(course);
  };
  const findUsersForCourse = async (req, res) => {
    if (!req.session["currentUser"]) {
      res.sendStatus(401);
      return;
    }
    const { cid } = req.params;
    const users = await enrollmentsDao.findUsersForCourse(cid);
    res.json(users);
  };
  app.get("/api/courses", findAllCourses);
  app.post("/api/courses", createCourse);
  app.put("/api/courses/:courseId", updateCourse);
  app.delete("/api/courses/:courseId", deleteCourse);
  app.get("/api/courses/:cid/users", findUsersForCourse);
}
