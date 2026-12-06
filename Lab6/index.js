import mongoose from "mongoose";
import TodosDao from "./todos/dao.js";

export default function Lab6(app) {
  const todosDao = TodosDao();

  // readyState 1 means connected
  app.get("/lab6/status", (req, res) => {
    res.json({
      connected: mongoose.connection.readyState === 1,
      database: mongoose.connection.name || null,
    });
  });

  app.get("/lab6/todos", async (req, res) => {
    const { completed } = req.query;
    if (completed) {
      const todos = await todosDao.findTodosByCompleted(completed === "true");
      res.json(todos);
      return;
    }
    const todos = await todosDao.findAllTodos();
    res.json(todos);
  });
  app.get("/lab6/todos/:id", async (req, res) => {
    const todo = await todosDao.findTodoById(req.params.id);
    if (!todo) {
      res.sendStatus(404);
      return;
    }
    res.json(todo);
  });
  app.post("/lab6/todos", async (req, res) => {
    const todo = await todosDao.createTodo(req.body);
    res.json(todo);
  });
  app.put("/lab6/todos/:id", async (req, res) => {
    const todo = await todosDao.updateTodo(req.params.id, req.body);
    if (!todo) {
      res.sendStatus(404);
      return;
    }
    res.json(todo);
  });
  app.delete("/lab6/todos/:id", async (req, res) => {
    await todosDao.deleteTodo(req.params.id);
    res.sendStatus(200);
  });
}
