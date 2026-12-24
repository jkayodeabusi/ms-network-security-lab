// Arrival time of a delivery. No packages needed, so the test runs without installing anything.
export function eta(startMinute, stops, minutesPerStop = 7) {
  if (!Number.isInteger(stops) || stops < 0) throw new RangeError('stops must be 0 or more');
  return startMinute + stops * minutesPerStop;
}
