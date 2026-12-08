/**
 * Splits the text of a command-line example into the commands the shell
 * would run one by one. A command may span several lines: a quoted string or
 * a $( ... ) left open, a line ending in "\", "|", "&&" or "||", a heredoc
 * body, or a while/for/if/case block. Each returned command keeps its lines
 * exactly as written, so joining the result with "\n" gives the input back.
 */
export function splitCommands(text: string): string[] {
  const commands: string[] = [];
  let current: string[] = [];
  // Open contexts: sq = '...', dq = "...", paren = ( ... ) or $( ... ).
  const stack: ("sq" | "dq" | "paren")[] = [];
  let block = 0; // open do/if/case/{ blocks
  const heredocs: string[] = []; // delimiters waiting for their body
  let inBody = false;

  for (const line of text.split("\n")) {
    current.push(line);

    if (inBody) {
      if (line.replace(/^\t+/, "") === heredocs[0]) heredocs.shift();
      if (heredocs.length > 0) continue;
      inBody = false;
    } else {
      scanLine(line);
      if (heredocs.length > 0) {
        inBody = true;
        continue;
      }
    }

    const open = stack.length > 0 || block > 0;
    const joined = !inBody && /(\\|\||&&)\s*$/.test(line) && !/^\s*#/.test(line);
    if (!open && !joined) {
      commands.push(current.join("\n"));
      current = [];
    }
  }
  if (current.length > 0) commands.push(current.join("\n"));
  return commands;

  function scanLine(line: string) {
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      const top = stack[stack.length - 1];
      if (top === "sq") {
        if (c === "'") stack.pop();
        continue;
      }
      if (top === "dq") {
        if (c === "\\") i++;
        else if (c === '"') stack.pop();
        else if (c === "$" && line[i + 1] === "(") {
          stack.push("paren");
          i++;
        }
        continue;
      }
      // Outside quotes (top level or inside parentheses).
      if (c === "\\") {
        i++;
        continue;
      }
      if (c === "'") stack.push("sq");
      else if (c === '"') stack.push("dq");
      else if (c === "(") stack.push("paren");
      else if (c === ")" && top === "paren") stack.pop();
      else if (c === "#" && (i === 0 || /[\s;&|(]/.test(line[i - 1]))) return; // comment
      else if (c === "<" && line[i + 1] === "<" && line[i + 2] !== "<") {
        const m = /^<<-?\s*(['"]?)([A-Za-z_][A-Za-z0-9_]*)\1/.exec(line.slice(i));
        if (m) {
          heredocs.push(m[2]);
          i += m[0].length - 1;
        }
      } else if (/[a-z{}]/.test(c) && (i === 0 || /[\s;&|(]/.test(line[i - 1]))) {
        const word = /^[a-z]+|^[{}]/.exec(line.slice(i))![0];
        const after = line[i + word.length];
        if (after === undefined || /[\s;&|)]/.test(after)) {
          if (word === "do" || word === "if" || word === "case" || word === "{") block++;
          else if (word === "done" || word === "fi" || word === "esac" || word === "}") block--;
        }
        i += word.length - 1;
      }
    }
  }
}

// A line "#? text" above a command in examples/*.sh explains that command.
// Bash skips it as a comment; the box shows it behind the "?" button.
export const NOTE = /^\s*#\?\s?(.*)$/;

/** Command text without its "#?" note lines (what "copy all" copies). */
export function withoutNotes(command: string) {
  return command
    .split("\n")
    .filter((l) => !NOTE.test(l))
    .join("\n");
}
