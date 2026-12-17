// Opens the page's Confirm.astro dialog; true when the action was chosen.
export function confirmDialog(title: string, text: string, yes: string): Promise<boolean> {
  const d = document.querySelector<HTMLDialogElement>('[data-confirm]')!;
  d.querySelector('[data-confirm-title]')!.textContent = title;
  d.querySelector('[data-confirm-text]')!.textContent = text;
  d.querySelector('[data-confirm-yes]')!.textContent = yes;
  return new Promise((resolve) => {
    let answer = false;
    const yesB = d.querySelector<HTMLButtonElement>('[data-confirm-yes]')!;
    const noB = d.querySelector<HTMLButtonElement>('[data-confirm-no]')!;
    const onYes = () => { answer = true; d.close(); };
    const onNo = () => d.close();
    yesB.addEventListener('click', onYes);
    noB.addEventListener('click', onNo);
    d.addEventListener('close', () => {
      yesB.removeEventListener('click', onYes);
      noB.removeEventListener('click', onNo);
      resolve(answer);
    }, { once: true });
    d.showModal();
  });
}
