import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function AttemptsDao() {
  function createAttempt(attempt) {
    const newAttempt = { ...attempt, _id: uuidv4() };
    return model.create(newAttempt);
  }
  function countAttempts(quizId, userId) {
    return model.countDocuments({ quiz: quizId, user: userId });
  }
  function findLastAttempt(quizId, userId) {
    return model.findOne({ quiz: quizId, user: userId }).sort({ attemptNumber: -1 });
  }
  async function findLastAttemptsForCourse(courseId, userId) {
    // newest first, so the first attempt seen for a quiz is its last one
    const attempts = await model
      .find({ course: courseId, user: userId })
      .sort({ attemptNumber: -1 });
    const lastAttempts = [];
    for (const attempt of attempts) {
      const seen = lastAttempts.find((last) => last.quiz === attempt.quiz);
      if (!seen) {
        lastAttempts.push(attempt);
      }
    }
    return lastAttempts;
  }
  async function findLastAttemptsForQuiz(quizId) {
    // newest first, so the first attempt seen for a student is their last one
    const attempts = await model.find({ quiz: quizId }).sort({ attemptNumber: -1 });
    const lastAttempts = [];
    for (const attempt of attempts) {
      const seen = lastAttempts.find((last) => last.user === attempt.user);
      if (!seen) {
        lastAttempts.push(attempt);
      }
    }
    return lastAttempts;
  }
  function findBestAttempt(quizId, userId) {
    // most points first; a tie goes to the later attempt
    return model.findOne({ quiz: quizId, user: userId }).sort({ score: -1, attemptNumber: -1 });
  }
  async function findBestAttemptsForQuiz(quizId) {
    // most points first, so the first attempt seen for a student is their best one
    const attempts = await model.find({ quiz: quizId }).sort({ score: -1, attemptNumber: -1 });
    const bestAttempts = [];
    for (const attempt of attempts) {
      const seen = bestAttempts.find((best) => best.user === attempt.user);
      if (!seen) {
        bestAttempts.push(attempt);
      }
    }
    return bestAttempts;
  }
  function deleteAttemptsForUser(userId) {
    return model.deleteMany({ user: userId });
  }
  function deleteAttemptsForQuiz(quizId) {
    return model.deleteMany({ quiz: quizId });
  }
  function deleteAttemptsForCourse(courseId) {
    return model.deleteMany({ course: courseId });
  }
  return {
    createAttempt, countAttempts, findLastAttempt, findBestAttempt, findBestAttemptsForQuiz, deleteAttemptsForUser, findLastAttemptsForCourse,
    findLastAttemptsForQuiz, deleteAttemptsForQuiz, deleteAttemptsForCourse,
  };
}
