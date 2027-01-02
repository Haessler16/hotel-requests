import type { Metadata } from "next";

import { CatalogAdminWorkspace } from "@/components/catalogs/catalog-admin-workspace";

export const metadata: Metadata = {
  title: "Catálogos, serviços e menus",
};

export default function CatalogsPage() {
  return <CatalogAdminWorkspace />;
}
