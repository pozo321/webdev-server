import mongoose from "mongoose";

const answerSchema = new mongoose.Schema(
  { question: String, answer: String, correct: Boolean },
  { _id: false },
);

const attemptSchema = new mongoose.Schema(
  {
    _id: String,
    quiz: { type: String, ref: "QuizModel" },
    course: { type: String, ref: "CourseModel" },
    user: { type: String, ref: "UserModel" },
    attemptNumber: Number,
    answers: [answerSchema],
    score: Number,
    totalPoints: Number,
    submittedAt: Date,
  },
  { collection: "attempts" },
);
// One attempt number per student per quiz: two submits at the same moment cannot both be stored.
attemptSchema.index({ quiz: 1, user: 1, attemptNumber: 1 }, { unique: true });
export default attemptSchema;
