import type { ReactNode, SVGProps } from "react";
import type { NavIcon } from "@/lib/navigation";

type IconProps = SVGProps<SVGSVGElement>;

function Svg(props: IconProps) {
  return (
    <svg
      viewBox="0 0 20 20"
      width="18"
      height="18"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.5"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
      {...props}
    />
  );
}

const paths: Record<NavIcon | "menu" | "close", ReactNode> = {
  dashboard: (
    <>
      <rect x="3" y="3" width="6" height="7" rx="1" />
      <rect x="11" y="3" width="6" height="4" rx="1" />
      <rect x="3" y="12" width="6" height="5" rx="1" />
      <rect x="11" y="9" width="6" height="8" rx="1" />
    </>
  ),
  products: (
    <>
      <path d="M10 2.5 17 6v8l-7 3.5L3 14V6l7-3.5Z" />
      <path d="M3 6l7 3.5L17 6M10 9.5v8" />
    </>
  ),
  movements: <path d="M4 7h11m0 0-3-3m3 3-3 3M16 13H5m0 0 3-3m-3 3 3 3" />,
  suppliers: (
    <>
      <path d="M2.5 5.5h9v8h-9zM11.5 8h3.2l2.8 2.8v2.7h-6" />
      <circle cx="6" cy="14.5" r="1.5" />
      <circle cx="14" cy="14.5" r="1.5" />
    </>
  ),
  reports: <path d="M4 16V9m4 7V4m4 12v-5m4 5V7M3 16.5h14" />,
  settings: (
    <>
      <circle cx="10" cy="10" r="2.5" />
      <path d="M10 2.5v2M10 15.5v2M2.5 10h2M15.5 10h2M4.7 4.7l1.4 1.4M13.9 13.9l1.4 1.4M4.7 15.3l1.4-1.4M13.9 6.1l1.4-1.4" />
    </>
  ),
  menu: <path d="M3.5 6h13M3.5 10h13M3.5 14h13" />,
  close: <path d="M5 5l10 10M15 5 5 15" />,
};

export function Icon({ name, ...props }: { name: NavIcon | "menu" | "close" } & IconProps) {
  return <Svg {...props}>{paths[name]}</Svg>;
}
