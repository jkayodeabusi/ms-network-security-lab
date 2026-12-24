// T2·09 · A tiny stand-in for the pump console. Lab only, not for medical use.
import semver from 'semver';
import { microgramsPerMinute } from '@orrin/dose-units';
export const describe = (firmware, mgPerHour) => {
  if (!semver.satisfies(firmware, '>=4.0.0 <5.0.0')) return `firmware ${firmware}: not supported`;
  return `firmware ${firmware}: ${microgramsPerMinute(mgPerHour).toFixed(1)} mcg/min`;
};
