const form = document.getElementById('contact-form');
        const page = document.getElementById('contact-page');
        const country = document.getElementById('country');
        const status = document.getElementById('form-status');
        const storageKey = 'contact-form-responses';

        country.addEventListener('change', () => {
            if (country.value === 'United States') {
                window.location.assign('https://en.wikipedia.org/wiki/Lists_of_mass_shootings_in_the_United_States');
                return;
            }
            page.classList.toggle('is-upside-down', country.value === 'Australia');
        });

        form.addEventListener('submit', (event) => {
            event.preventDefault();
            const response = Object.fromEntries(new FormData(form).entries());
            response.submittedAt = new Date().toISOString();
            try {
                const stored = JSON.parse(localStorage.getItem(storageKey) || '[]');
                const saved = Array.isArray(stored) ? stored : [];
                saved.push(response);
                localStorage.setItem(storageKey, JSON.stringify(saved));
                form.reset();
                page.classList.remove('is-upside-down');
                status.textContent = 'Response saved in this browser.';
            } catch (error) {
                status.textContent = 'Could not save this response in browser storage.';
            }
        });
