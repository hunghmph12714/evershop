import React from 'react';

// Trà Kể brand colours (moss green + gold), applied on top of the default
// storefront theme by overriding its CSS variables.
const CSS = "/* Tr\u00e0 K\u1ec3 \u2014 brand colours: deep moss green + gold, from the logo */\n:root:root {\n  --primary: #1f4d2e;\n  --primary-foreground: #f7f0dc;\n  --secondary: #f4eedc;\n  --secondary-foreground: #1f4d2e;\n  --accent: #f4eedc;\n  --accent-foreground: #1f4d2e;\n  --ring: #c9a54a;\n  --trake-gold: #c9a54a;\n  --trake-gold-dark: #a8862f;\n  --trake-green-dark: #173a26;\n}\n/* Primary buttons: green with cream text, gold on hover */\n[data-slot=\"button\"].bg-primary,\nbutton.bg-primary, a.bg-primary {\n  background-color: var(--primary);\n  color: var(--primary-foreground);\n  border: 1px solid var(--trake-gold);\n}\n[data-slot=\"button\"].bg-primary:hover,\nbutton.bg-primary:hover, a.bg-primary:hover {\n  background-color: var(--trake-gold);\n  color: var(--trake-green-dark);\n}\n/* Outline / secondary buttons pick up the brand colours */\n[data-slot=\"button\"][class*=\"border\"]:not(.bg-primary):hover {\n  border-color: var(--trake-gold);\n  color: var(--primary);\n}\n/* Links and accents */\n.evershop-text-block a, .prose a { color: var(--primary); }\n.evershop-text-block a:hover, .prose a:hover { color: var(--trake-gold-dark); }\ninput:focus-visible, select:focus-visible, textarea:focus-visible { outline-color: var(--trake-gold); }\n";

export default function BrandStyle() {
  return <style dangerouslySetInnerHTML={{ __html: CSS }} />;
}

export const layout = {
  areaId: 'head',
  sortOrder: 100
};
