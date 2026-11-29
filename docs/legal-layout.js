(() => {
  'use strict';

  const isTerms = document.body.dataset.page === 'terms';
  const isPrivacy = !isTerms;

  const navLinkClass = 'hover:text-red-600 transition';
  const navActiveClass = 'text-red-600 font-semibold transition flex items-center gap-1.5';
  const footerLinkClass = 'hover:text-slate-800 transition';
  const footerActiveClass = 'text-red-600 font-semibold hover:underline';

  const privacyNav = isPrivacy
    ? `<a href="privacy.html" class="${navActiveClass}"><i class="fa-solid fa-shield-halved text-xs text-red-600" aria-hidden="true"></i> Quyền riêng tư</a>`
    : `<a href="privacy.html" class="${navLinkClass}">Quyền riêng tư</a>`;

  const termsNav = isTerms
    ? `<a href="terms.html" class="${navActiveClass}"><i class="fa-solid fa-file-contract text-xs text-red-600" aria-hidden="true"></i> Điều khoản</a>`
    : `<a href="terms.html" class="${navLinkClass}">Điều khoản</a>`;

  const headerHtml = `
  <header class="fixed top-0 left-0 right-0 z-50 bg-slate-50/90 backdrop-blur-md border-b border-slate-200/80 transition-all">
    <div class="max-w-6xl mx-auto px-6 h-16 flex justify-between items-center">
      <a href="index.html#hero" class="text-xl font-bold text-slate-900 tracking-tight flex items-center gap-2.5">
        <img src="favicon.png" alt="Vie Lịch" class="w-8 h-8 rounded-lg object-contain shadow-xs" />
        <span class="text-red-600">Vie Lịch</span>
      </a>
      <nav class="hidden md:flex items-center space-x-6 text-sm font-medium text-slate-600">
        <a href="index.html#hero" class="${navLinkClass}">Trang chủ</a>
        <a href="index.html#download" class="${navLinkClass}">Tải về</a>
        <a href="index.html#screenshots" class="${navLinkClass}">Giao diện</a>
        <a href="index.html#features" class="${navLinkClass}">Tính năng</a>
        ${privacyNav}
        ${termsNav}
      </nav>
      <div class="flex items-center space-x-3">
        <a href="https://github.com/toanbbpro/vie_lich" target="_blank" rel="noopener noreferrer" title="GitHub" aria-label="GitHub" class="text-slate-500 hover:text-slate-900 transition p-1.5">
          <i class="fa-brands fa-github text-xl" aria-hidden="true"></i>
        </a>
        <a href="index.html#download" class="bg-red-600 hover:bg-red-700 text-white px-3.5 py-1.5 rounded-xl text-xs font-semibold transition shadow-sm">
          Tải app
        </a>
      </div>
    </div>
  </header>`;

  const footerHtml = `
  <footer class="w-full py-6 border-t border-slate-200 max-w-6xl mx-auto px-6 flex flex-col sm:flex-row justify-between items-center text-xs text-slate-500 gap-3">
    <p>© 2026 Vie Lịch. Phát triển bởi <a href="https://github.com/toanbbpro" target="_blank" rel="noopener noreferrer" class="text-slate-700 font-medium hover:underline">toanbbpro</a>.</p>
    <div class="flex flex-wrap gap-5">
      <a href="privacy.html" class="${isPrivacy ? footerActiveClass : footerLinkClass}">Chính sách quyền riêng tư</a>
      <a href="terms.html" class="${isTerms ? footerActiveClass : footerLinkClass}">Điều khoản dịch vụ</a>
      <a href="https://github.com/toanbbpro/vie_lich/releases" target="_blank" rel="noopener noreferrer" class="${footerLinkClass}">Bản phát hành</a>
      <a href="https://github.com/toanbbpro/vie_lich/blob/main/LICENSE" target="_blank" rel="noopener noreferrer" class="${footerLinkClass}">License</a>
      <a href="https://github.com/toanbbpro/vie_lich/issues" target="_blank" rel="noopener noreferrer" class="${footerLinkClass}">Báo lỗi / Góp ý</a>
    </div>
  </footer>`;

  document.body.insertAdjacentHTML('afterbegin', headerHtml);
  document.body.insertAdjacentHTML('beforeend', footerHtml);
})();
