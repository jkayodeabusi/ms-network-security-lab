import { JSONPath } from 'jsonpath-plus';

// Route rules: pick the stops that match a path, for example $.stops[?(@.weight > 20)]
export const matching = (route, path) => JSONPath({ json: route, path });
