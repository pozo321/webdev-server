import mongoose from "mongoose";
const courseSchema = new mongoose.Schema(
  {
    _id: String,
    name: { type: String, required: true },
    number: String,
    startDate: String,
    endDate: String,
    department: String,
    credits: Number,
    description: String,
    image: String,
    term: String,
    author: String,
  },
  { collection: "courses" },
);
export default courseSchema;
