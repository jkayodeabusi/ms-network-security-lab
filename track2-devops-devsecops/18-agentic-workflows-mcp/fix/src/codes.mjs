// Is this guest code still good? Right code, and before the end date.
export const opens = (codes, code, now) => codes.some((c) => c.code === code && now < c.until);
