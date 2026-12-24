// T2·09 · Lab only, not for medical use.
export const microgramsPerMinute = (mgPerHour) => {
  if (!Number.isFinite(mgPerHour) || mgPerHour < 0) throw new RangeError('rate must be zero or more');
  return (mgPerHour * 1000) / 60;
};
