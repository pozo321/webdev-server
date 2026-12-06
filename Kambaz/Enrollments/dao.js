import model from "./model.js";
import { isFaculty } from "../roles.js";

export default function EnrollmentsDao() {
  async function findCoursesForUser(userId) {
    const enrollments = await model.find({ user: userId }).populate("course");
    // populate gives null when the course no longer exists: skip those
    return enrollments
      .map((enrollment) => enrollment.course)
      .filter((course) => course);
  }
  async function findUsersForCourse(courseId) {
    const enrollments = await model.find({ course: courseId }).populate("user");
    return enrollments
      .map((enrollment) => enrollment.user)
      .filter((user) => user);
  }
  async function enrollUserInCourse(userId, courseId) {
    const _id = `${userId}-${courseId}`;
    const existing = await model.findOne({ user: userId, course: courseId });
    if (existing) {
      return existing; // already enrolled: do not create a duplicate
    }
    return model.create({ user: userId, course: courseId, _id });
  }
  function unenrollUserFromCourse(user, course) {
    return model.deleteOne({ user, course });
  }
  function unenrollAllUsersFromCourse(courseId) {
    return model.deleteMany({ course: courseId });
  }
  async function isEnrolled(userId, courseId) {
    return (await model.findOne({ user: userId, course: courseId })) !== null;
  }
  // Faculty and admin may look at any course (answers stay hidden unless they manage it).
  // Everyone else must be enrolled in the course.
  async function canViewCourse(user, courseId) {
    return isFaculty(user) || (await isEnrolled(user._id, courseId));
  }
  function unenrollUserFromAllCourses(userId) {
    return model.deleteMany({ user: userId });
  }
  return {
    isEnrolled, canViewCourse, unenrollUserFromAllCourses, findCoursesForUser, findUsersForCourse, enrollUserInCourse,
    unenrollUserFromCourse, unenrollAllUsersFromCourse,
  };
}
