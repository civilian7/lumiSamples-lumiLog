// Types of lumilog.js.
export const TRACE: 0;
export const DEBUG: 1;
export const INFO: 2;
export const WARN: 3;
export const ERROR: 4;
export const FATAL: 5;

export type Level = 0 | 1 | 2 | 3 | 4 | 5;
export type DetailType = "json" | "xml" | "html" | "sql" | "yaml" | "text" | "binary";

/** Starts sending. The viewer lists the program as "app (pid)". */
export function start(app: string): void;
/** Sends what is left (for at most a few seconds). */
export function stop(): Promise<void>;
/** Sensitive values in the texts and the details are replaced by stars before they are sent (also: LUMI_LOG_MASK=1). */
export function mask(on?: boolean): void;
/** text with its sensitive values replaced by stars (what mask(true) does to every entry). */
export function maskText(text: string): string;

export function info(tag: string, text: string): void;
export function warn(tag: string, text: string): void;
export function error(tag: string, text: string): void;
export function log(level: Level, tag: string, text: string, detail?: string, detailType?: DetailType): void;
/** Bytes as the detail: the viewer shows them in its hex view. */
export function logBytes(level: Level, tag: string, text: string, bytes: Uint8Array | ArrayLike<number>): void;
/** A value as the detail: the viewer shows it as indented JSON. */
export function logObject(level: Level, tag: string, text: string, value: unknown): void;
/** console.debug, .log, .info, .warn, .error go to the viewer as well. */
export function captureConsole(tag?: string): void;
