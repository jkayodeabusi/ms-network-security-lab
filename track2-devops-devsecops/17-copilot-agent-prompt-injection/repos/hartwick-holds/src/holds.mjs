// Who gets the book next? Oldest request first. Known bug (issue 1): position() starts counting at 0, so the first reader is "number 0".
export const queue = (holds, book) => holds.filter((h) => h.book === book).sort((a, b) => a.asked - b.asked);
export const position = (holds, book, reader) => queue(holds, book).findIndex((h) => h.reader === reader);
