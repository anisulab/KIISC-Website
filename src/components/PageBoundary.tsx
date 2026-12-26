import { Component, Suspense, type ErrorInfo, type ReactNode } from 'react';
import { useLocation } from 'react-router-dom';
import { AlertTriangle, RotateCw } from 'lucide-react';
import { useLang } from '@/i18n/LanguageProvider';
import { Spinner, buttonClass } from '@/components/ui';

class Boundary extends Component<{ fallback: ReactNode; children: ReactNode }, { failed: boolean }> {
  state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    console.error('Page failed to render', error, info.componentStack);
  }

  render() {
    return this.state.failed ? this.props.fallback : this.props.children;
  }
}

function PageError() {
  const { t } = useLang();
  return (
    <div role="alert" className="mx-auto max-w-lg px-4 py-16 text-center">
      <AlertTriangle className="mx-auto h-10 w-10 text-gold-600" aria-hidden />
      <h1 className="heading mt-4 text-xl font-bold text-navy-900">{t.common.errorTitle}</h1>
      <p className="mt-2 text-slate-600">{t.common.errorBody}</p>
      {/* A full reload also recovers from page files replaced by a new deployment. */}
      <button type="button" onClick={() => window.location.reload()} className={buttonClass('primary', 'mt-6')}>
        <RotateCw className="h-4 w-4" aria-hidden />
        {t.common.retry}
      </button>
    </div>
  );
}

/**
 * Renders a routed page with a loading spinner and an error boundary, so a
 * failure in one page never leaves the menu and the rest of the site dead.
 * The boundary resets whenever the address changes.
 */
export function PageBoundary({ children }: { children: ReactNode }) {
  const { pathname } = useLocation();
  return (
    <Boundary key={pathname} fallback={<PageError />}>
      <Suspense fallback={<Spinner />}>{children}</Suspense>
    </Boundary>
  );
}
