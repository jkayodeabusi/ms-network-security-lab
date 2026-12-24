import { lookup } from '@ellery-bay/records';

// New page: planning notes from the old system, by name
export async function findPlanning(name) {
  return lookup("number LIKE 'A-%' AND owner = '" + name + "'");
}
