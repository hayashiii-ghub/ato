// Each site ships on its own. Keep the same playback rules across the three demos.
export function bindTour(steps: readonly number[], show: (step: number, round: number) => void) {
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  const end = steps.length - 1;
  let step = 0;
  let round = 0;
  let running = false;
  let timer: ReturnType<typeof setTimeout> | undefined;
  let tour: HTMLElement;

  function draw() {
    clearTimeout(timer);
    show(still.matches ? end : step, round);
    if (!running || still.matches) return;
    timer = setTimeout(() => {
      step = step === end ? 0 : step + 1;
      if (step === 0) round++;
      draw();
    }, steps[step]);
  }

  // Allow a short landscape viewport to fill with a taller demo. Exclude the sticky header.
  const rootMargin = "-56px 0px 0px";
  const stage = new IntersectionObserver(
    (entries) => {
      const entry = entries.at(-1)!;
      if (entry.target !== tour) return;
      const height = Math.min(
        entry.boundingClientRect.height,
        entry.rootBounds?.height ?? Infinity,
      );
      // On a short screen the task should start before the bottom of the demo is in view.
      const visible = height > 0 && entry.intersectionRect.height >= height * 0.45;
      if (running === visible) return;
      running = visible;
      tour.dataset.seen = running ? "play" : "wait";
      draw();
    },
    { rootMargin, threshold: Array.from({ length: 21 }, (_, i) => i / 20) },
  );
  // The fixed header takes over the download action when the hero scrolls behind it.
  const download = new IntersectionObserver(
    (entries) => {
      const entry = entries.at(-1)!;
      if (entry.target.isConnected)
        document.body.toggleAttribute("data-compact-download", !entry.isIntersecting);
    },
    { rootMargin },
  );
  const pictures = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.target instanceof HTMLElement)
          entry.target.dataset.seen = entry.intersectionRatio >= 0.5 ? "play" : "wait";
      }
    },
    { threshold: 0.5 },
  );

  function watch() {
    stage.disconnect();
    pictures.disconnect();
    download.disconnect();
    download.observe(document.querySelector('.hero [data-launch="download"]')!);
    running = false;
    tour = document.querySelector<HTMLElement>(".tour")!;
    for (const el of document.querySelectorAll<HTMLElement>(".tour, [data-demo]")) {
      if (still.matches) delete el.dataset.seen;
      else {
        el.dataset.seen = "wait";
        if (!document.hidden) (el === tour ? stage : pictures).observe(el);
      }
    }
    draw();
  }

  still.addEventListener("change", watch);
  document.addEventListener("visibilitychange", watch);
  return watch;
}
