import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function QuizzesDao() {
  function findQuizzesForCourse(courseId) {
    return model.find({ course: courseId });
  }
  function findQuizById(quizId) {
    return model.findById(quizId);
  }
  function createQuiz(quiz) {
    const newQuiz = { ...quiz, _id: uuidv4() };
    return model.create(newQuiz);
  }
  async function updateQuiz(quizId, quizUpdates) {
    // points is always the sum of the question points.
    // Without questions in the update, points stays as it is.
    const updates = { ...quizUpdates };
    if (Array.isArray(updates.questions)) {
      let points = 0;
      for (const question of updates.questions) {
        points = points + Number(question.points || 0);
      }
      updates.points = points;
    } else {
      delete updates.points;
    }
    await model.updateOne(
      { _id: quizId },
      { $set: updates },
      { runValidators: true },
    );
    return model.findById(quizId);
  }
  function deleteQuiz(quizId) {
    return model.deleteOne({ _id: quizId });
  }
  function deleteQuizzesForCourse(courseId) {
    return model.deleteMany({ course: courseId });
  }
  return {
    findQuizzesForCourse, findQuizById, createQuiz,
    updateQuiz, deleteQuiz, deleteQuizzesForCourse,
  };
}
