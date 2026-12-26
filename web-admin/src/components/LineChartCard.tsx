interface Point {
  label: string;
  value: number;
}

interface LineChartCardProps {
  title: string;
  badge?: string;
  subtitle?: string;
  points: Point[];
  color?: string;
  headerExtra?: React.ReactNode;
}

function shortRp(val: number): string {
  if (Math.abs(val) >= 1_000_000_000) return `Rp.${(val / 1_000_000_000).toFixed(1)}M`;
  if (Math.abs(val) >= 1_000_000) return `Rp.${(val / 1_000_000).toFixed(1)}jt`;
  if (Math.abs(val) >= 1_000) return `Rp.${Math.round(val / 1_000)}rb`;
  return `Rp.${Math.round(val)}`;
}

export default function LineChartCard({
  title,
  badge,
  subtitle,
  points,
  color = '#10b981',
  headerExtra,
}: LineChartCardProps) {
  const width = 600;
  const height = 180;
  const padL = 72;
  const padR = 16;
  const padT = 14;
  const padB = 26;

  const vals = points.map((p) => p.value);
  const minVal = vals.length ? Math.min(0, ...vals) : 0;
  const maxVal = vals.length ? Math.max(1, ...vals) : 1;
  const range = maxVal - minVal || 1;
  const plotW = width - padL - padR;
  const plotH = height - padT - padB;

  const coords = points.map((p, i) => {
    const x = points.length <= 1 ? padL + plotW / 2 : padL + (i / (points.length - 1)) * plotW;
    const y = padT + plotH - ((p.value - minVal) / range) * plotH;
    return { x, y, label: p.label };
  });

  const linePath = coords.map((c, i) => `${i === 0 ? 'M' : 'L'} ${c.x} ${c.y}`).join(' ');
  const areaPath =
    coords.length > 0
      ? `${linePath} L ${coords[coords.length - 1].x} ${padT + plotH} L ${coords[0].x} ${padT + plotH} Z`
      : '';

  const gradId = `grad-${title.replace(/[^a-zA-Z0-9]/g, '')}`;

  return (
    <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
      <div className="flex items-start justify-between gap-2">
        <div>
          <h3 className="text-base font-semibold text-slate-900">{title}</h3>
          {subtitle && <p className="text-xs font-mono text-slate-500 mt-0.5">{subtitle}</p>}
        </div>
        {badge && (
          <span className="px-2.5 py-1 rounded-full text-xs font-medium bg-slate-100 border border-slate-200 text-slate-600">
            {badge}
          </span>
        )}
      </div>

      {headerExtra}

      <div className="rounded-2xl border border-slate-100 bg-slate-50/40 p-2">
        {points.length === 0 ? (
          <p className="text-center text-xs text-slate-400 py-14">Belum ada data grafik</p>
        ) : (
          <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-44 overflow-visible">
            <defs>
              <linearGradient id={gradId} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={color} stopOpacity="0.22" />
                <stop offset="100%" stopColor={color} stopOpacity="0.0" />
              </linearGradient>
            </defs>

            {[0, 0.5, 1].map((t, idx) => {
              const y = padT + plotH * (1 - t);
              const labelVal = minVal + range * t;
              return (
                <g key={idx}>
                  <line x1={padL} y1={y} x2={width - padR} y2={y} stroke="#e2e8f0" strokeWidth="1" />
                  <text
                    x={padL - 8}
                    y={y + 4}
                    textAnchor="end"
                    className="fill-slate-400 text-[10px]"
                  >
                    {shortRp(labelVal)}
                  </text>
                </g>
              );
            })}

            {areaPath && <path d={areaPath} fill={`url(#${gradId})`} />}
            {linePath && (
              <path
                d={linePath}
                fill="none"
                stroke={color}
                strokeWidth="2.5"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
            )}

            {coords.map((c, idx) => (
              <circle key={idx} cx={c.x} cy={c.y} r="3.2" fill="#ffffff" stroke={color} strokeWidth="2" />
            ))}

            {coords.length > 0 && (
              <>
                <text x={coords[0].x} y={height - 4} textAnchor="start" className="fill-slate-400 text-[10px]">
                  {coords[0].label}
                </text>
                <text
                  x={coords[Math.floor(coords.length / 2)].x}
                  y={height - 4}
                  textAnchor="middle"
                  className="fill-slate-400 text-[10px]"
                >
                  {coords[Math.floor(coords.length / 2)].label}
                </text>
                <text
                  x={coords[coords.length - 1].x}
                  y={height - 4}
                  textAnchor="end"
                  className="fill-slate-400 text-[10px]"
                >
                  {coords[coords.length - 1].label}
                </text>
              </>
            )}
          </svg>
        )}
      </div>
    </div>
  );
}
