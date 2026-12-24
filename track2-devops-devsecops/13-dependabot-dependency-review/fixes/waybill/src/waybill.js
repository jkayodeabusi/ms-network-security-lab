import * as mupdf from 'mupdf';

// Reads the text of the first page of a scanned waybill
export const firstPage = (bytes) => mupdf.Document.openDocument(bytes, 'application/pdf').loadPage(0).toStructuredText().asText();
