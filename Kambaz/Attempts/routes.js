import AttemptsDao from "./dao.js";
import QuizzesDao from "../Quizzes/dao.js";
import { gradeAttempt, addCorrectAnswers } from "./grade.js";
import UsersDao from "../Users/dao.js";
import CoursesDao from "../Courses/dao.js";
import EnrollmentsDao from "../Enrollments/dao.js";
import { isFaculty, canManageCourse } from "../roles.js";
import { hideAnswers } from "../Quizzes/routes.js";

export default function AttemptRoutes(app) {
  const dao = AttemptsDao();
  const quizzesDao = QuizzesDao();
  const usersDao = UsersDao();
  const coursesDao = CoursesDao();
  const enrollmentsDao = EnrollmentsDao();

  const attemptsAllowed = (quiz) => {
    return quiz.multipleAttempts ? quiz.howManyAttempts : 1;
  };
  // The questions come with the student's own attempt (the code was checked to make it).
  // Right answers are sent to the student only if the quiz allows it.
  const attemptForStudent = (quiz, attempt) => {
    const result = attempt.toObject();
    if (quiz.showCorrectAnswers) {
      result.answers = addCorrectAnswers(quiz, result.answers);
      result.questions = quiz.toObject().questions;
    } else {
      result.questions = hideAnswers(quiz, true).questions;
    }
    return result;
  };

  const createAttempt = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    if (isFaculty(currentUser)) {
      res.status(403).json({ message: "Students only" });
      return;
    }
    const quiz = await quizzesDao.findQuizById(req.params.quizId);
    if (!quiz || !quiz.published) {
      res.status(403).json({ message: "Quiz is not published" });
      return;
    }
    if (!(await enrollmentsDao.canViewCourse(currentUser, quiz.course))) {
      res.status(403).json({ message: "Not enrolled in this course" });
      return;
    }
    const now = new Date();
    if (quiz.availableDate && now < quiz.availableDate) {
      res.status(403).json({ message: "Quiz is not available yet" });
      return;
    }
    if (quiz.untilDate && now > quiz.untilDate) {
      res.status(403).json({ message: "Quiz is closed" });
      return;
    }
    if (quiz.accessCode && quiz.accessCode !== req.body.accessCode) {
      res.status(403).json({ message: "Wrong access code" });
      return;
    }
    const used = await dao.countAttempts(quiz._id, currentUser._id);
    if (used >= attemptsAllowed(quiz)) {
      res.status(403).json({ message: "No attempts left" });
      return;
    }
    const graded = gradeAttempt(quiz, req.body.answers);
    let attempt;
    try {
      attempt = await dao.createAttempt({
        quiz: quiz._id,
        course: quiz.course,
        user: currentUser._id,
        attemptNumber: used + 1,
        answers: graded.answers,
        score: graded.score,
        totalPoints: graded.totalPoints,
        submittedAt: now,
      });
    } catch (error) {
      // 11000 = duplicate key: another submit already took this attempt number
      if (error.code === 11000) {
        res.status(403).json({ message: "No attempts left" });
        return;
      }
      throw error;
    }
    res.json(attemptForStudent(quiz, attempt));
  };
  const findCurrentAttempt = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const quiz = await quizzesDao.findQuizById(req.params.quizId);
    if (!quiz) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    // students see nothing about an unpublished quiz
    if (!quiz.published && !isFaculty(currentUser)) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    if (!(await enrollmentsDao.canViewCourse(currentUser, quiz.course))) {
      res.status(403).json({ message: "Not enrolled in this course" });
      return;
    }
    const used = await dao.countAttempts(quiz._id, currentUser._id);
    const last = await dao.findLastAttempt(quiz._id, currentUser._id);
    const best = await dao.findBestAttempt(quiz._id, currentUser._id);
    res.json({
      attemptsAllowed: attemptsAllowed(quiz),
      attemptsUsed: used,
      lastAttempt: last ? attemptForStudent(quiz, last) : null,
      highestScore: best ? best.score : null,
      highestTotal: best ? best.totalPoints : null,
    });
  };
  const findCurrentAttemptsForCourse = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const attempts = await dao.findLastAttemptsForCourse(
      req.params.courseId,
      currentUser._id,
    );
    const rows = [];
    for (const attempt of attempts) {
      const best = await dao.findBestAttempt(attempt.quiz, currentUser._id);
      rows.push({
        quiz: attempt.quiz,
        score: attempt.score,
        totalPoints: attempt.totalPoints,
        attemptNumber: attempt.attemptNumber,
        submittedAt: attempt.submittedAt,
        highestScore: best.score,
        highestTotal: best.totalPoints,
      });
    }
    res.json(rows);
  };

  // Faculty report: each student's last attempt in attempts[], with their highest score.
  // The average, highest and lowest in stats use each student's best attempt (one value per student).
  const findResultsForQuiz = async (req, res) => {
    const currentUser = req.session["currentUser"];
    if (!currentUser) {
      res.sendStatus(401);
      return;
    }
    const quiz = await quizzesDao.findQuizById(req.params.quizId);
    if (!quiz) {
      res.status(404).json({ message: "Quiz not found" });
      return;
    }
    const course = await coursesDao.findCourseById(quiz.course);
    if (!course || !canManageCourse(currentUser, course)) {
      res.status(403).json({ message: "Not your course" });
      return;
    }
    const lastAttempts = await dao.findLastAttemptsForQuiz(quiz._id);
    const bestAttempts = await dao.findBestAttemptsForQuiz(quiz._id);
    const attempts = [];
    const bestScores = [];
    for (const attempt of lastAttempts) {
      const user = await usersDao.findUserById(attempt.user);
      if (user) {
        const best = bestAttempts.find((b) => b.user === attempt.user);
        bestScores.push(best.score);
        attempts.push({
          userId: user._id,
          username: user.username,
          firstName: user.firstName,
          lastName: user.lastName,
          attemptNumber: attempt.attemptNumber,
          score: attempt.score,
          totalPoints: attempt.totalPoints,
          submittedAt: attempt.submittedAt,
          highestScore: best.score,
          highestTotal: best.totalPoints,
        });
      }
    }
    const scores = bestScores;
    const total = scores.reduce((sum, score) => sum + score, 0);
    const stats = { count: scores.length, average: 0, highest: 0, lowest: 0 };
    if (scores.length > 0) {
      stats.average = Math.round((total / scores.length) * 10) / 10;
      stats.highest = Math.max(...scores);
      stats.lowest = Math.min(...scores);
    }
    res.json({ attempts, stats });
  };

  app.post("/api/quizzes/:quizId/attempts", createAttempt);
  app.get("/api/quizzes/:quizId/results", findResultsForQuiz);
  app.get("/api/quizzes/:quizId/attempts/current", findCurrentAttempt);
  app.get("/api/courses/:courseId/attempts/current", findCurrentAttemptsForCourse);
}
