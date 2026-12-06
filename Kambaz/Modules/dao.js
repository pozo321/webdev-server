import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function ModulesDao() {
  function findModulesForCourse(courseId) {
    return model.find({ course: courseId });
  }
  function createModule(module) {
    const newModule = { ...module, _id: uuidv4() };
    return model.create(newModule);
  }
  function deleteModule(moduleId) {
    return model.deleteOne({ _id: moduleId });
  }
  function deleteModulesForCourse(courseId) {
    return model.deleteMany({ course: courseId });
  }
  async function updateModule(moduleId, moduleUpdates) {
    await model.updateOne({ _id: moduleId }, { $set: moduleUpdates });
    return model.findById(moduleId);
  }
  return {
    findModulesForCourse, createModule, deleteModule,
    deleteModulesForCourse, updateModule,
  };
}
