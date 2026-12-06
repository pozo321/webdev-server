import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function AssignmentsDao() {
  function findAssignmentsForCourse(courseId) {
    return model.find({ course: courseId });
  }
  function createAssignment(assignment) {
    const newAssignment = { ...assignment, _id: uuidv4() };
    return model.create(newAssignment);
  }
  function deleteAssignment(assignmentId) {
    return model.deleteOne({ _id: assignmentId });
  }
  function deleteAssignmentsForCourse(courseId) {
    return model.deleteMany({ course: courseId });
  }
  async function updateAssignment(assignmentId, assignmentUpdates) {
    await model.updateOne({ _id: assignmentId }, { $set: assignmentUpdates });
    return model.findById(assignmentId);
  }
  return {
    findAssignmentsForCourse, createAssignment,
    deleteAssignment, deleteAssignmentsForCourse, updateAssignment,
  };
}
