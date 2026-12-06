import mongoose from "mongoose";
const userSchema = new mongoose.Schema(
  {
    _id: String,
    username: { type: String, required: true },
    password: { type: String, required: true },
    firstName: String,
    lastName: String,
    email: String,
    dob: Date,
    role: {
      type: String,
      enum: ["STUDENT", "FACULTY", "ADMIN", "USER", "TA"],
      default: "USER",
    },
    loginId: String,
    section: String,
    lastActivity: String,
    totalActivity: String,
  },
  {
    collection: "users",
    // the password never leaves the server: every user JSON drops it
    toJSON: {
      transform: (doc, user) => {
        delete user.password;
        return user;
      },
    },
  },
);
export default userSchema;
