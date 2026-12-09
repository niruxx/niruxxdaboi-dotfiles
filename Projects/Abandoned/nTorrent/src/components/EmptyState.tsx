import { motion } from "motion/react";

export function EmptyState({
  icon,
  title,
  subtitle,
}: {
  icon: string;
  title: string;
  subtitle?: string;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.96 }}
      animate={{ opacity: 1, scale: 1 }}
      transition={{ duration: 0.25, ease: [0.2, 0, 0, 1] }}
      className="flex h-full flex-col items-center justify-center gap-3 text-center"
    >
      <span className="material-symbols-rounded text-[56px] text-ink-muted/60">{icon}</span>
      <div>
        <p className="text-base font-medium text-ink">{title}</p>
        {subtitle && <p className="mt-1 text-sm text-ink-muted">{subtitle}</p>}
      </div>
    </motion.div>
  );
}
