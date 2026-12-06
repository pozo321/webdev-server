import { v4 as uuidv4 } from "uuid";
import model from "./model.js";

export default function UsersDao() {
  const createUser = (user) => {
    const newUser = { ...user, _id: uuidv4() };
    return model.create(newUser);
  };
  const findAllUsers = () => model.find();
  const findUsersByRole = (role) => model.find({ role });
  const findUsersByPartialName = (partialName) => {
    // escape special characters so the text is searched as typed, not as a pattern
    const escaped = partialName.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const regex = new RegExp(escaped, "i"); // 'i' makes it case-insensitive
    return model.find({
      $or: [{ firstName: { $regex: regex } }, { lastName: { $regex: regex } }],
    });
  };
  const findUserById = (userId) => model.findById(userId);
  const findUserByUsername = (username) => model.findOne({ username });
  const findUserByCredentials = (username, password) =>
    model.findOne({ username, password });
  const updateUser = (userId, user) =>
    model.updateOne({ _id: userId }, { $set: user }, { runValidators: true });
  const deleteUser = (userId) => model.findByIdAndDelete(userId);
  return {
    createUser, findAllUsers, findUsersByRole, findUsersByPartialName,
    findUserById, findUserByUsername, findUserByCredentials,
    updateUser, deleteUser,
  };
}
