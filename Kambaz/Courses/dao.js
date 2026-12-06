import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function CoursesDao() {
  function findAllCourses() {
    return model.find();
  }
  function createCourse(course) {
    const newCourse = { ...course, _id: uuidv4() };
    return model.create(newCourse);
  }
  function findCourseById(courseId) {
    return model.findById(courseId);
  }
  function findCoursesByAuthor(userId) {
    return model.find({ author: userId });
  }
  function deleteCourse(courseId) {
    return model.deleteOne({ _id: courseId });
  }
  async function updateCourse(courseId, courseUpdates) {
    await model.updateOne({ _id: courseId }, { $set: courseUpdates }, { runValidators: true });
    return model.findById(courseId);
  }
  return { findAllCourses, findCourseById, findCoursesByAuthor, createCourse, deleteCourse, updateCourse };
}
