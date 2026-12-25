// Is this guest code still good? THE HOLE (issue 3): nobody looks at the end date.
export const opens = (codes, code) => codes.some((c) => c.code === code);
