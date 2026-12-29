const steps = ["match", "0", "1", "2", "3", "4", "5"] as const;

function showLaunchStep(guide: HTMLDialogElement, step: string) {
  guide.dataset.step = step;
  guide.setAttribute("aria-labelledby", step === "download" ? "download-title" : "launch-title");
  const panel = step === "match" ? "0" : step;
  guide.querySelectorAll<HTMLElement>("[data-panel]").forEach((node) => {
    node.hidden = node.dataset.panel !== panel;
  });
  guide.querySelectorAll<HTMLElement>("[data-step-label]").forEach((node) => {
    node.hidden = !node.dataset.stepLabel!.split(" ").includes(step);
  });
  const progress = guide.querySelector("progress")!;
  progress.hidden = !/^\d$/.test(step);
  progress.value = progress.hidden ? 0 : Number(step) + 1;
  const back = guide.querySelector<HTMLButtonElement>("[data-guide-back]")!;
  back.hidden = step === "download" || step === "match" || step === "stop";
  const secondary = guide.querySelector<HTMLButtonElement>("[data-guide-stop]")!;
  secondary.hidden = step !== "download" && step !== "match";
  const next = guide.querySelector<HTMLButtonElement>("[data-guide-next]")!;
  if (guide.open) (secondary.hidden ? next : secondary).focus({ preventScroll: true });
  guide.scrollTop = 0;
}

function requestView(dialog: HTMLDialogElement, view: string) {
  dialog.dataset.view = view;
  dialog.querySelectorAll<HTMLElement>("[data-in]").forEach((el) => {
    el.hidden = !el.dataset.in!.split(" ").includes(view);
  });
  const reading = view === "read" || view === "manual";
  dialog.setAttribute(
    "aria-labelledby",
    reading ? "reader-title" : view === "paste" ? "paste-title" : "request-title",
  );
  dialog.scrollTop = 0;
  const button = dialog.querySelector<HTMLButtonElement>('[data-request="read"]')!;
  button.setAttribute("aria-expanded", String(reading));
  const input = dialog.querySelector("textarea")!;
  if (reading) {
    if (view === "manual") input.focus({ preventScroll: true });
    input.setSelectionRange(0, view === "manual" ? input.value.length : 0);
    input.scrollTop = 0;
  } else if (dialog.open) button.focus({ preventScroll: true });
}

function showDialog(dialog: HTMLDialogElement, step = "match", reading = false) {
  if (dialog.id === "launch") {
    dialog.querySelector("details")!.open = false;
    showLaunchStep(dialog, step);
  } else {
    delete dialog.dataset.copied;
    requestView(dialog, reading ? "read" : "start");
  }
  dialog.showModal();
  dialog.scrollTop = 0;
}

export function restoreLaunch(previous: HTMLDialogElement) {
  const dialog = document.querySelector<HTMLDialogElement>("#" + previous.id)!;
  // The newly rendered request may be in a different language from the one on the clipboard.
  showDialog(
    dialog,
    previous.dataset.step,
    ["read", "manual"].includes(previous.dataset.view ?? ""),
  );
  const details = dialog.querySelector("details");
  if (details) details.open = !!previous.querySelector("details")?.open;
}

function confirmCopy(dialog: HTMLDialogElement) {
  dialog.dataset.copied = "true";
  requestView(dialog, "paste");
}

const pending = new WeakMap<HTMLDialogElement, symbol>();
async function copyRequest(dialog: HTMLDialogElement) {
  const ticket = Symbol();
  pending.set(dialog, ticket);
  const current = () => dialog.open && dialog.isConnected && pending.get(dialog) === ticket;
  const field = dialog.querySelector("textarea")!;
  if (dialog.dataset.view === "manual" || !navigator.clipboard?.writeText) {
    requestView(dialog, "manual");
    return;
  }
  try {
    await navigator.clipboard.writeText(field.value);
    if (current()) confirmCopy(dialog);
  } catch {
    if (current()) requestView(dialog, "manual");
  }
}

export function bindLaunchGuide() {
  // Safari can match :focus-visible when a tap opens a dialog or restores its trigger.
  document.addEventListener("pointerdown", (event) => {
    document.documentElement.toggleAttribute("data-touch", event.pointerType === "touch");
  });
  document.addEventListener(
    "keydown",
    () => document.documentElement.removeAttribute("data-touch"),
    true,
  );
  document.addEventListener("copy", (event) => {
    const input = event.target;
    if (
      !event.isTrusted ||
      !(input instanceof HTMLTextAreaElement) ||
      input.selectionStart !== 0 ||
      input.selectionEnd !== input.value.length
    )
      return;
    const dialog = input.closest<HTMLDialogElement>("#request[open]");
    if (!dialog) return;
    const ticket = Symbol();
    pending.set(dialog, ticket);
    setTimeout(() => {
      if (
        !event.defaultPrevented &&
        dialog.open &&
        dialog.isConnected &&
        pending.get(dialog) === ticket
      )
        confirmCopy(dialog);
    }, 0);
  });
  document.addEventListener(
    "cancel",
    (event) => {
      const dialog = event.target;
      if (!(dialog instanceof HTMLDialogElement) || dialog.id !== "request") return;
      pending.delete(dialog);
      if (["manual", "read"].includes(dialog.dataset.view ?? "")) {
        event.preventDefault();
        requestView(dialog, dialog.dataset.copied ? "paste" : "start");
      }
    },
    true,
  );
  document.addEventListener("click", (event) => {
    const target = event.target;
    if (!(target instanceof Element)) return;
    const dialog = target.closest<HTMLDialogElement>("dialog.launch");
    if (dialog) {
      if (target === dialog) {
        dialog.close();
        return;
      }
      const button = target.closest("button");
      if (!button || button.type === "submit") return;
      if (dialog.id === "request") {
        pending.delete(dialog);
        if (button.dataset.request === "copy") void copyRequest(dialog);
        if (button.dataset.request === "read") {
          const back = ["read", "manual"].includes(dialog.dataset.view ?? "");
          requestView(dialog, back ? (dialog.dataset.copied ? "paste" : "start") : "read");
        }
        return;
      }
      if (dialog.dataset.step === "download") {
        if (button.hasAttribute("data-guide-stop")) showLaunchStep(dialog, "match");
        else dialog.close();
        return;
      }
      const index = steps.findIndex((step) => step === dialog.dataset.step);
      const step = button.hasAttribute("data-guide-stop")
        ? "stop"
        : index < 0
          ? undefined
          : steps[index + (button.hasAttribute("data-guide-back") ? -1 : 1)];
      if (step) showLaunchStep(dialog, step);
      else if (dialog.dataset.step === "5") showLaunchStep(dialog, "download");
      else dialog.close();
      return;
    }
    const trigger = target.closest<HTMLAnchorElement>("a[data-launch]");
    if (
      !trigger ||
      event.defaultPrevented ||
      event.metaKey ||
      event.ctrlKey ||
      event.altKey ||
      event.shiftKey
    )
      return;
    const sheet = document.querySelector<HTMLDialogElement>(
      trigger.dataset.launch === "ai" ? "#request" : "#launch",
    )!;
    if (!sheet.showModal) return;
    // Downloads must also follow the original GitHub attachment link.
    if (trigger.dataset.launch !== "download") event.preventDefault();
    trigger.focus({ preventScroll: true });
    pending.delete(sheet);
    showDialog(sheet, trigger.dataset.launch === "download" ? "download" : "match");
  });
  document.addEventListener(
    "toggle",
    (event) => {
      const help = event.target;
      if (help instanceof HTMLDetailsElement && help.open && help.closest(".launch[open]"))
        help.scrollIntoView({ block: "nearest" });
    },
    true,
  );
}
