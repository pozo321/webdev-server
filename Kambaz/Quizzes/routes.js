import QuizzesDao from "./dao.js";
import AttemptsDao from "../Attempts/dao.js";
import { gradeAttempt, addCorrectAnswers } from "../Attempts/grade.js";
import CoursesDao from "../Courses/dao.js";
import EnrollmentsDao from "../Enrollments/dao.js";
import { canManageCourse } from "../roles.js";

// Only the course manager sees which answers are right and the access code.
// A quiz with an access code shows no questions until the code is entered.
export function hideAnswers(quiz, showQuestions = false) {
  const copy = quiz.toObject();
  copy.questionCount = copy.questions.length;
  copy.requiresAccessCode = Boolean(copy.accessCode);
  if (copy.requiresAccessCode && !showQuestions) {
    copy.questions = [];
  }
  delete copy.accessCode;
  for (const question of copy.questions) {
    delete question.correctAnswer;
    delete question.answers;
    for (const choice of question.choices) {
      delete choice.correct;
    }
  }
  return copy;
}

export default function QuizRoutes(app) {
  const dao = QuizzesDao();
  const attemptsDao = AttemptsDao();
  const coursesDao = CoursesDao();
  const enrollmentsDao = EnrollmentsDao();

  // True when the caller manages the course. Otherwise sends 401, 404 or 403.
  const checkCourseManager = async (req, res, courseId) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return false;
    }
    const course = await coursesDao.findCourseById(courseId);
    if (!course) {
      res.status(404).json({ message: "Course not found" });
      return false;
    }
    if (!canManageCourse(currentUser, course)) {
      res.status(403).json({ message: "Not your course" });
      return false;
    }
    return true;
  };
  // Returns the quiz when the caller manages its course. Otherwise sends 401, 404 or 403.
  const findQuizToManage = async (req, res) => {
    if (!req.session["currentUser"]) {
      res.sendStatus(401);
      return null;
    }
    const quiz = await dao.findQuizById(req.params.quizId);
    if (!quiz) {
      res.status(404).json({ message: "Quiz not found" });
      return null;
    }
    if (!(await checkCourseManager(req, res, quiz.course))) {
      return null;
    }
    return quiz;
  };

  // True when the user is signed in and manages the course (author or ADMIN).
  const managesCourse = async (user, courseId) => {
    const course = await coursesDao.findCourseById(courseId);
    return course !== null && canManageCourse(user, course);
  };

  const findQuizzesForCourse = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const quizzes = await dao.findQuizzesForCourse(req.params.courseId);
    if (await managesCourse(currentUser, req.params.courseId)) {
      res.json(quizzes);
      return;
    }
    if (!(await enrollmentsDao.canViewCourse(currentUser, req.params.courseId))) {
      res.status(403).json({ message: "Not enrolled in this course" });
      return;
    }
    const published = quizzes.filter((quiz) => quiz.published);
    res.json(published.map((quiz) => hideAnswers(quiz)));
  };
  const createQuiz = async (req, res) => {
    if (!(await checkCourseManager(req, res, req.params.courseId))) {
      return;
    }
    const quiz = { ...req.body, course: req.params.courseId };
    const newQuiz = await dao.createQuiz(quiz);
    res.json(newQuiz);
  };
  const findQuizById = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const quiz = await dao.findQuizById(req.params.quizId);
    if (!quiz) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    if (await managesCourse(currentUser, quiz.course)) {
      res.json(quiz);
      return;
    }
    if (!quiz.published) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    if (!(await enrollmentsDao.canViewCourse(currentUser, quiz.course))) {
      res.status(403).json({ message: "Not enrolled in this course" });
      return;
    }
    res.json(hideAnswers(quiz));
  };
  const updateQuiz = async (req, res) => {
    const oldQuiz = await findQuizToManage(req, res);
    if (!oldQuiz) {
      return;
    }
    // The quiz cannot move to another course.
    const quizUpdates = { ...req.body, course: oldQuiz.course };
    delete quizUpdates._id;
    const quiz = await dao.updateQuiz(req.params.quizId, quizUpdates);
    res.json(quiz);
  };
  const deleteQuiz = async (req, res) => {
    if (!(await findQuizToManage(req, res))) {
      return;
    }
    const { quizId } = req.params;
    await attemptsDao.deleteAttemptsForQuiz(quizId);
    await dao.deleteQuiz(quizId);
    res.json({ deleted: true });
  };
  // Grades the answers but does not save anything.
  const previewQuiz = async (req, res) => {
    const quiz = await findQuizToManage(req, res);
    if (!quiz) {
      return;
    }
    const currentUser = req.session["currentUser"];
    const graded = gradeAttempt(quiz, req.body.answers);
    res.json({
      _id: "preview",
      quiz: quiz._id,
      course: quiz.course,
      user: currentUser._id,
      attemptNumber: 0,
      answers: addCorrectAnswers(quiz, graded.answers),
      score: graded.score,
      totalPoints: graded.totalPoints,
      submittedAt: new Date(),
    });
  };

  // Checks the access code. A correct code returns the questions, without the answers.
  const checkAccessCode = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const quiz = await dao.findQuizById(req.params.quizId);
    if (!quiz || !quiz.published) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    if (!(await enrollmentsDao.canViewCourse(currentUser, quiz.course))) {
      res.status(403).json({ message: "Not enrolled in this course" });
      return;
    }
    if (quiz.accessCode && quiz.accessCode !== req.body.accessCode) {
      res.status(403).json({ message: "Wrong access code" });
      return;
    }
    res.json({ ok: true, quiz: hideAnswers(quiz, true) });
  };

  app.get("/api/courses/:courseId/quizzes", findQuizzesForCourse);
  app.post("/api/courses/:courseId/quizzes", createQuiz);
  app.get("/api/quizzes/:quizId", findQuizById);
  app.put("/api/quizzes/:quizId", updateQuiz);
  app.delete("/api/quizzes/:quizId", deleteQuiz);
  app.post("/api/quizzes/:quizId/preview", previewQuiz);
  app.post("/api/quizzes/:quizId/access", checkAccessCode);
}
