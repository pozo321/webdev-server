import AssignmentsDao from "./dao.js";
import CoursesDao from "../Courses/dao.js";

export default function AssignmentRoutes(app) {
  const dao = AssignmentsDao();
  const coursesDao = CoursesDao();
  const findAssignmentsForCourse = async (req, res) => {
    const { courseId } = req.params;
    const assignments = await dao.findAssignmentsForCourse(courseId);
    res.json(assignments);
  };
  const createAssignmentForCourse = async (req, res) => {
    const { courseId } = req.params;
    if (!(await coursesDao.findCourseById(courseId))) {
      res.status(404).json({ message: "Course not found" });
      return;
    }
    const assignment = { ...req.body, course: courseId };
    const newAssignment = await dao.createAssignment(assignment);
    res.json(newAssignment);
  };
  const deleteAssignment = async (req, res) => {
    const { assignmentId } = req.params;
    await dao.deleteAssignment(assignmentId);
    res.sendStatus(200);
  };
  const updateAssignment = async (req, res) => {
    const { assignmentId } = req.params;
    const assignmentUpdates = req.body;
    const assignment = await dao.updateAssignment(assignmentId, assignmentUpdates);
    if (!assignment) {
      res.sendStatus(404);
      return;
    }
    res.json(assignment);
  };
  app.get("/api/courses/:courseId/assignments", findAssignmentsForCourse);
  app.post("/api/courses/:courseId/assignments", createAssignmentForCourse);
  app.delete("/api/assignments/:assignmentId", deleteAssignment);
  app.put("/api/assignments/:assignmentId", updateAssignment);
}
