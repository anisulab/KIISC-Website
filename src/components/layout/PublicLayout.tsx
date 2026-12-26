import { useEffect } from 'react';
import { PageBoundary } from '@/components/PageBoundary';
import { Outlet, useLocation } from 'react-router-dom';
import { useLang } from '@/i18n/LanguageProvider';
import Header from './Header';
import Footer from './Footer';

export default function PublicLayout() {
  const { t } = useLang();
  const { pathname } = useLocation();

  useEffect(() => window.scrollTo(0, 0), [pathname]);

  return (
    <div className="flex min-h-screen flex-col">
      <a
        href="#main"
        className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-[60] focus:rounded-md focus:bg-gold-500 focus:px-4 focus:py-2 focus:font-semibold focus:text-navy-950"
      >
        {t.common.skipToContent}
      </a>
      <Header />
      <main id="main" className="flex-1">
        <PageBoundary>
          <Outlet />
        </PageBoundary>
      </main>
      <Footer />
    </div>
  );
}
