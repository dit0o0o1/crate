"use client";

import React from "react";

export function ModalSheet({ label, close, children }: {
  label: string;
  close: () => void;
  children: React.ReactNode;
}) {
  const dialog = React.useRef<HTMLDialogElement>(null);
  const pressedBackdrop = React.useRef(false);
  React.useLayoutEffect(() => {
    const panel = dialog.current!;
    const top = window.scrollY;
    const body = document.body;
    const saved = { position: body.style.position, top: body.style.top, width: body.style.width };
    const root = document.documentElement;
    const overflow = root.style.overflow;
    root.style.overflow = "hidden";
    Object.assign(body.style, { position: "fixed", top: "-" + top + "px", width: "100%" });
    panel.showModal();
    return () => {
      panel.close();
      Object.assign(body.style, saved);
      root.style.overflow = overflow;
      window.scrollTo({ top, behavior: "instant" });
    };
  }, []);

  return (
    <dialog ref={dialog} aria-label={label} className="sheet-backdrop add-dialog" style={{ overflow: "hidden" }}
      onCancel={e => { e.preventDefault(); close(); }}
      onPointerDown={e => { pressedBackdrop.current = e.target === e.currentTarget; }}
      onClick={e => {
        if (pressedBackdrop.current && e.target === e.currentTarget) close();
        pressedBackdrop.current = false;
      }}>
      {children}
    </dialog>
  );
}
