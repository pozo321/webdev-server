import model from "./model.js";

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
    const existing = await model.findById(_id);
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
  return {
    findCoursesForUser, findUsersForCourse, enrollUserInCourse,
    unenrollUserFromCourse, unenrollAllUsersFromCourse,
  };
}
