// FACULTY and ADMIN can manage quizzes. Every other role is treated as a student.
export function isFaculty(user) {
  return user.role === "FACULTY" || user.role === "ADMIN";
}

// ADMIN manages every course. FACULTY manages only the courses they author.
export function canManageCourse(user, course) {
  return user.role === "ADMIN" || (user.role === "FACULTY" && course.author === user._id);
}
