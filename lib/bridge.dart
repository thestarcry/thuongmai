import 'dart:convert';

String fillPickup(String text) =>
    '''
(() => {
 if (location.origin !== "https://abc.vn") return false;
 const input = document.querySelector('input[name="diemdon_taxi"]');
 if (!input || input.disabled || input.readOnly) return false;
 input.value = ${jsonEncode(text)};
 input.dispatchEvent(new Event("input", {bubbles:true}));
 input.dispatchEvent(new Event("change", {bubbles:true}));
 input.scrollIntoView({block:"center", behavior:"smooth"});
 return true;
})()
''';

String setTicket(String? value) =>
    '''
(() => {
 if (location.origin !== "https://abc.vn") return false;
 const ticket = ${jsonEncode(value)};
 for (const form of document.forms) {
   form.querySelector('input[data-abc-ticket]')?.remove();
   const action = new URL(form.action, document.baseURI);
   if (!ticket || form.method.toLowerCase() !== 'post' ||
       action.origin !== 'https://abc.vn' || action.pathname !== '/lienhe_taxi.php' ||
       !form.querySelector('[name="diemdon_taxi"]')) continue;
   const input = document.createElement('input');
   input.type='hidden'; input.name='abc_push_ticket';
   input.dataset.abcTicket='1';input.value=ticket;form.appendChild(input);
   return true;
 }
 return false;
})()
''';
