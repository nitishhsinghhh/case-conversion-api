import { convertText, ConvertResponse, validateConvertRequest } from "../api/wordCaseApi";

const inputElement = document.querySelector<HTMLTextAreaElement>("#inputText")!;
const choiceElement = document.querySelector<HTMLSelectElement>("#choice")!;
const outputElement = document.querySelector<HTMLDivElement>("#output")!;
const convertButton = document.querySelector<HTMLButtonElement>("#convertButton")!;
const clearButton = document.querySelector<HTMLButtonElement>("#clearButton")!;
const copyButton = document.querySelector<HTMLButtonElement>("#copyButton")!;
const themeToggle = document.querySelector<HTMLButtonElement>("#themeToggle")!;
const mobileMenu = document.querySelector<HTMLButtonElement>("#mobileMenu")!;
const sidebar = document.querySelector<HTMLElement>(".sidebar")!;
const sidebarOverlay = document.querySelector<HTMLDivElement>("#sidebarOverlay")!;
const characterCount = document.querySelector<HTMLSpanElement>("#characterCount")!;
const byteCount = document.querySelector<HTMLSpanElement>("#byteCount")!;
const wordCount = document.querySelector<HTMLSpanElement>("#wordCount")!;
const lineCount = document.querySelector<HTMLSpanElement>("#lineCount")!;
const conversionPreview = document.querySelector<HTMLElement>("#conversionPreview")!;
const resultStatus = document.querySelector<HTMLSpanElement>("#resultStatus")!;
const processingTime = document.querySelector<HTMLSpanElement>("#processingTime")!;
const apiStatus = document.querySelector<HTMLDivElement>("#apiStatus")!;
const engineStatus = document.querySelector<HTMLSpanElement>("#engineStatus")!;
const toast = document.querySelector<HTMLDivElement>("#toast")!;
const inputValidation = document.querySelector<HTMLDivElement>("#inputValidation")!;

let lastOutput = "";
let toastTimer: number | undefined;
const MAX_INPUT_BYTES = 5 * 1024 * 1024;

const conversionNames: Record<string, string> = {
  "1": "alternating case",
  "2": "capitalize words",
  "3": "lower case",
  "4": "upper case",
  "5": "sentence case",
  "6": "toggle case",
  "7": "reverse string",
  "8": "remove vowels",
  "9": "remove spaces",
  "10": "invert words",
  "11": "snake case",
  "12": "kebab case",
  "13": "leet speak"
};

function updateMetrics(): void {
  const text = inputElement.value;
  const characters = text.length;
  const bytes = new TextEncoder().encode(text).length;
  const words = text.trim() ? text.trim().split(/\s+/).length : 0;
  const lines = text ? text.split(/\n/).length : 0;

  characterCount.textContent = `${characters.toLocaleString()} ${characters === 1 ? "character" : "characters"}`;
  byteCount.textContent = `${bytes.toLocaleString()} ${bytes === 1 ? "byte" : "bytes"}`;
  wordCount.textContent = words.toLocaleString();
  lineCount.textContent = lines.toLocaleString();
  conversionPreview.textContent = conversionNames[choiceElement.value] || "selected conversion";

  const overLimit = bytes > MAX_INPUT_BYTES;
  const whitespaceOnly = text.length > 0 && !text.trim();

  inputElement.classList.toggle("invalid", overLimit || whitespaceOnly);
  byteCount.classList.toggle("limit-exceeded", overLimit);

  if (overLimit) {
    inputValidation.textContent = "Text exceeds the 5 MiB native input limit.";
  } else if (whitespaceOnly) {
    inputValidation.textContent = "Text cannot contain only whitespace.";
  } else {
    inputValidation.textContent = "";
  }
}

function showToast(message: string, type: "success" | "error" = "success"): void {
  toast.textContent = message;
  toast.dataset.type = type;
  toast.classList.add("visible");
  window.clearTimeout(toastTimer);
  toastTimer = window.setTimeout(() => toast.classList.remove("visible"), 2600);
}

function setLoading(loading: boolean): void {
  convertButton.disabled = loading;
  convertButton.classList.toggle("loading", loading);
  convertButton.querySelector("span")!.textContent = loading ? "Converting..." : "Convert text";
}

async function onConvert(): Promise<void> {
  const text = inputElement.value;
  const choice = Number(choiceElement.value);
  const validationError = validateConvertRequest({ text, choice });

  if (validationError) {
    inputValidation.textContent = validationError;
    inputElement.classList.toggle("invalid", validationError.includes("Text"));
    choiceElement.classList.toggle("invalid", validationError.includes("conversion"));
    showToast(validationError, "error");
    inputElement.focus();
    return;
  }

  inputElement.classList.remove("invalid");
  choiceElement.classList.remove("invalid");
  inputValidation.textContent = "";

  setLoading(true);
  outputElement.className = "output-content loading";
  outputElement.innerHTML = '<div class="skeleton-line"></div><div class="skeleton-line short"></div>';
  resultStatus.innerHTML = '<span class="status-dot"></span> Processing';
  processingTime.textContent = "";
  copyButton.disabled = true;

  const startedAt = performance.now();

  try {
    const result: ConvertResponse = await convertText({
      text,
      choice: Number(choiceElement.value)
    });

    if (result.convertedText === "ERROR_BUFFER_OVERFLOW_LIMIT_5MB") {
      throw new Error("Text exceeds the 5 MiB native input limit.");
    }

    if (result.convertedText.startsWith("ERROR_")) {
      throw new Error(result.convertedText);
    }

    const elapsed = Math.round(performance.now() - startedAt);
    lastOutput = result.convertedText;

    outputElement.className = "output-content";
    outputElement.textContent = lastOutput;
    copyButton.disabled = false;
    processingTime.textContent = `${elapsed} ms`;
    resultStatus.innerHTML = '<span class="status-dot success"></span> Conversion complete';
    engineStatus.textContent = "Ready";
    apiStatus.innerHTML = '<span class="status-dot"></span><div><small>API status</small><strong>Connected</strong></div>';
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unexpected error";
    lastOutput = "";
    outputElement.className = "output-content error";
    outputElement.innerHTML = `<p>${message.replace(/</g, "&lt;").replace(/>/g, "&gt;")}</p>`;
    resultStatus.innerHTML = '<span class="status-dot error"></span> Conversion failed';
    processingTime.textContent = "";
    engineStatus.textContent = "Offline";
    apiStatus.innerHTML = '<span class="status-dot error"></span><div><small>API status</small><strong>Offline</strong></div>';
    showToast("Unable to reach the conversion API.", "error");
  } finally {
    setLoading(false);
  }
}

async function checkApiConnection(): Promise<void> {
  apiStatus.innerHTML =
    '<span class="status-dot neutral"></span><div><small>API status</small><strong>Connecting...</strong></div>';

  try {
    const endpoint =
      (import.meta.env.VITE_API_URL as string | undefined)?.replace(/\/$/, "") ||
      "http://localhost:5000";

    const controller = new AbortController();
    const timeout = window.setTimeout(() => controller.abort(), 5000);

    try {
      const response = await fetch(
        `${endpoint}/swagger/v3/swagger.json`,
        {
          method: "GET",
          headers: {
            Accept: "application/json"
          },
          signal: controller.signal
        }
      );

      if (!response.ok) {
        throw new Error(`API returned HTTP ${response.status}`);
      }

      apiStatus.innerHTML =
        '<span class="status-dot success"></span><div><small>API status</small><strong>Connected</strong></div>';

      engineStatus.textContent = "Ready";
    } finally {
      window.clearTimeout(timeout);
    }
  } catch (error) {
    console.error("[CaseForge] API connectivity check failed:", error);

    apiStatus.innerHTML =
      '<span class="status-dot error"></span><div><small>API status</small><strong>Offline</strong></div>';
  }
}

async function copyOutput(): Promise<void> {
  if (!lastOutput) return;

  try {
    await navigator.clipboard.writeText(lastOutput);
    showToast("Copied to clipboard.");
  } catch {
    showToast("Clipboard access is unavailable.", "error");
  }
}

function clearInput(): void {
  inputElement.value = "";
  inputElement.classList.remove("invalid");
  choiceElement.classList.remove("invalid");
  inputValidation.textContent = "";
  lastOutput = "";
  outputElement.className = "output-content empty";
  outputElement.innerHTML = "<p>Ready for transformation</p>";
  copyButton.disabled = true;
  resultStatus.innerHTML = '<span class="status-dot neutral"></span> Awaiting input';
  processingTime.textContent = "";
  updateMetrics();
  inputElement.focus();
}

function toggleSidebar(open: boolean): void {
  sidebar.classList.toggle("open", open);
  sidebarOverlay.classList.toggle("visible", open);
}

inputElement.addEventListener("input", updateMetrics);
choiceElement.addEventListener("change", updateMetrics);
convertButton.addEventListener("click", onConvert);
clearButton.addEventListener("click", clearInput);
copyButton.addEventListener("click", copyOutput);
themeToggle.addEventListener("click", () => {
  const isDark = document.documentElement.dataset.theme === "dark";
  document.documentElement.dataset.theme = isDark ? "light" : "dark";
  localStorage.setItem("caseforge-theme", isDark ? "light" : "dark");
});
mobileMenu.addEventListener("click", () => toggleSidebar(!sidebar.classList.contains("open")));
sidebarOverlay.addEventListener("click", () => toggleSidebar(false));

document.addEventListener("keydown", (event) => {
  if ((event.metaKey || event.ctrlKey) && event.key === "Enter") {
    event.preventDefault();
    void onConvert();
  }
});

const savedTheme = localStorage.getItem("caseforge-theme");
const preferredTheme = window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
document.documentElement.dataset.theme = savedTheme || preferredTheme;

updateMetrics();
void checkApiConnection();
