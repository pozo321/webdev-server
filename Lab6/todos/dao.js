import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function TodosDao() {
  const findAllTodos = () => model.find();
  const createTodo = (todo) => model.create({ ...todo, _id: uuidv4() });
  const updateTodo = async (todoId, todoUpdates) => {
    await model.updateOne({ _id: todoId }, { $set: todoUpdates });
    return model.findById(todoId);
  };
  const deleteTodo = (todoId) => model.deleteOne({ _id: todoId });
  return { findAllTodos, createTodo, updateTodo, deleteTodo };
}
