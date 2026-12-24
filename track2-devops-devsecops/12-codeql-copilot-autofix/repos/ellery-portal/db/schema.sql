CREATE TABLE permits (number text, owner text, street text, is_public boolean);
CREATE TABLE holidays (day date, name text);

GRANT SELECT ON permits TO PUBLIC;
GRANT SELECT ON holidays TO PUBLIC;
