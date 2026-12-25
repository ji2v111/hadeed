import { Compass, EllipsisVertical, Share, SquarePlus } from 'lucide-react'; import { t } from '../lib/i18n';
/** Browsers that cannot show an install window themselves. */
export function InstallHelp() {
  const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1), l = ios ? [[Compass, t('افتح هذه الصفحة في Safari', 'Open this page in Safari')], [Share, t('اضغط زر المشاركة', 'Tap the Share button')], [SquarePlus, t('اختر "إضافة إلى الشاشة الرئيسية"', 'Choose "Add to Home Screen"')]] as const : [[EllipsisVertical, t('افتح قائمة المتصفح', 'Open the browser menu')], [SquarePlus, t('اختر "تثبيت التطبيق" أو "إضافة إلى الشاشة الرئيسية"', 'Choose "Install app" or "Add to Home screen"')]] as const;
  return <ol className="col" style={{ listStyle: 'none', margin: 0, padding: 0, gap: 12 }}>{l.map(([I, x], i) => <li key={i} className="row"><span className="ico" style={{ background: 'var(--soft)', color: 'var(--atext)' }}><I size={22} /></span><span className="g m">{x}</span><span className="num d t20">{i + 1}</span></li>)}</ol>;
}
