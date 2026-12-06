import mongoose from "mongoose";
const todoSchema = new mongoose.Schema(
  {
    _id: String,
    title: { type: String, required: true },
    completed: { type: Boolean, default: false },
  },
  { collection: "todos", toJSON: { virtuals: true } },
);
export default todoSchema;
