// Text shown as "the right answer" for a question.
export function correctAnswerText(question) {
  if (question.type === "Multiple Choice") {
    const choice = question.choices.find((c) => c.correct);
    return choice ? choice.text : "";
  }
  if (question.type === "True/False") {
    return question.correctAnswer ? "True" : "False";
  }
  return question.answers[0] || "";
}

function isCorrect(question, answer) {
  if (question.type === "Multiple Choice") {
    const choice = question.choices.find((c) => c._id === answer);
    return choice ? choice.correct : false;
  }
  if (question.type === "True/False") {
    return String(question.correctAnswer) === answer;
  }
  const typed = answer.trim().toLowerCase();
  return question.answers.some((a) => a.trim().toLowerCase() === typed);
}

// answers: [{ question, answer }]. Returns every question graded.
export function gradeAttempt(quiz, sentAnswers) {
  // Bad input (not a list) counts as no answers.
  const answers = Array.isArray(sentAnswers) ? sentAnswers : [];
  const graded = [];
  let score = 0;
  let totalPoints = 0;
  for (const question of quiz.questions) {
    const given = answers.find((a) => a && a.question === question._id);
    const answer = given ? String(given.answer) : "";
    const correct = isCorrect(question, answer);
    graded.push({ question: question._id, answer, correct });
    totalPoints = totalPoints + question.points;
    if (correct) {
      score = score + question.points;
    }
  }
  return { answers: graded, score, totalPoints };
}

// Adds the right answer text to each graded answer (only when it is sent, never stored).
export function addCorrectAnswers(quiz, answers) {
  return answers.map((a) => {
    const question = quiz.questions.find((q) => q._id === a.question);
    return { ...a, correctAnswer: question ? correctAnswerText(question) : "" };
  });
}
