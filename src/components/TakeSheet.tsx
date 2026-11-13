"use client";

import { useState } from "react";
import { api } from "@/lib/api";
import { countOf } from "@/lib/text";
import type { Item } from "@/lib/types";
import type { Run } from "./EventScreen";
import { Sheet } from "./Sheet";
import { Button } from "./ui";

// "Ice ×3": choose how many you're bringing. The rest stays in Outstanding.
export function TakeSheet({ item, run, onClose }: { item: Item | null; run: Run; onClose: () => void }) {
  const [shown, setShown] = useState(item);
  if (item && item !== shown) setShown(item);
  return (
    <Sheet open={item !== null} onClose={onClose} title={shown ? `How many ${shown.name}?` : ""}>
      {shown && <Picker key={shown.id} item={shown} run={run} onClose={onClose} />}
    </Sheet>
  );
}

function Picker({ item, run, onClose }: { item: Item; run: Run; onClose: () => void }) {
  const total = countOf(item.quantity) ?? 1;
  const [count, setCount] = useState(total);
  const step = (d: number) => setCount((c) => Math.min(total, Math.max(1, c + d)));

  return (
    <div>
      <p className="text-[15px] text-muted">
        {total} needed. Bring what you can; the rest stays in Outstanding for someone else.
      </p>

      <div className="mt-6 flex items-center justify-center gap-6">
        <button
          type="button"
          onClick={() => step(-1)}
          disabled={count <= 1}
          className="grid size-14 place-items-center rounded-full border border-line text-3xl font-semibold disabled:opacity-30"
          aria-label="One fewer"
        >
          &minus;
        </button>
        <p className="min-w-24 text-center" aria-live="polite">
          <span className="font-display text-6xl font-extrabold tabular-nums">{count}</span>
          <span className="block text-sm text-muted">of {total}</span>
        </p>
        <button
          type="button"
          onClick={() => step(1)}
          disabled={count >= total}
          className="grid size-14 place-items-center rounded-full border border-line text-3xl font-semibold disabled:opacity-30"
          aria-label="One more"
        >
          +
        </button>
      </div>

      {total <= 12 && (
        <div className="mt-5 flex flex-wrap justify-center gap-2">
          {Array.from({ length: total }, (_, i) => i + 1).map((n) => (
            <button
              key={n}
              type="button"
              onClick={() => setCount(n)}
              aria-pressed={count === n}
              className={`min-h-10 min-w-10 rounded-full px-3 text-[15px] font-semibold tabular-nums ${count === n ? "bg-ink text-paper" : "border border-line"}`}
            >
              {n === total ? `All ${n}` : n}
            </button>
          ))}
        </div>
      )}

      <Button
        className="mt-7 w-full"
        onClick={async () => {
          onClose();
          await run(() => api.takeItemPart(item.id, count));
        }}
      >
        {count === total ? `I'll bring all ${total}` : `I'll bring ${count}`}
      </Button>
      {count < total && (
        <p className="mt-2 text-center text-sm text-muted">
          {total - count} will stay in Outstanding.
        </p>
      )}
    </div>
  );
}
