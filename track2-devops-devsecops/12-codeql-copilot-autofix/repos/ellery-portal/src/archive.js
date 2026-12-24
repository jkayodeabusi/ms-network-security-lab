import { lookup } from '@ellery-bay/records';

// Permits from before 2015 sit in the old system. lookup() takes the text of a WHERE clause.
export async function findArchived(name) {
  return lookup("owner = '" + name + "'");
}
