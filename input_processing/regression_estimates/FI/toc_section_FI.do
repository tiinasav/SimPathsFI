/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     toc_section_FI.do
* DESCRIPTION:      Writes a list of the page's sections with links (a table
*                    of contents) into an already open summary-report HTML
*                    file, right below the banner and the run time.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-12-11, tiinasav): new, at the user's request
*       (every summary report starts with a list of its sections, as 11B
*       does). Called by 01B-10B and 12B-14B before their Overview. 11B
*       keeps its own hand-written list.
*
*       USAGE:
*           do "$dir_scripts/toc_section_FI.do" `h'
*       `h' is the handle of the open HTML file.
*
*       The list is filled in the browser from the page's own h2 and h3
*       headings when the page has loaded, so it always matches the
*       sections the run actually wrote: a section left out (data missing,
*       a model not run) gets no dead link, and a heading added later
*       appears without editing this file. A heading without an id gets
*       one (toc-1, toc-2, ...); h3 headings are listed under the h2 before
*       them. A link to a heading inside a closed details element opens it.
*       Without JavaScript the box shows only its title. The styles are
*       those of 11B's list (nav.toc).
*******************************************************************************/

args h

if "`h'" == "" {
    display as error "toc_section_FI.do: give the handle of the open HTML file."
    exit 198
}

file write `h' "<style>nav.toc{font-size:12px;background:#f8fafc;border:1px solid #e2e8f0;border-radius:8px;padding:.6rem 1rem;margin:0 0 1.2rem;max-width:1100px} nav.toc b{color:#1e293b} nav.toc ol{margin:.3rem 0 0;padding-left:1.3rem;columns:2;column-gap:2rem} nav.toc li{margin:.1rem 0;break-inside:avoid} nav.toc ul{margin:.1rem 0 .2rem;padding-left:1rem} nav.toc a{color:#1d4ed8;text-decoration:none} nav.toc a:hover{text-decoration:underline}</style>" _n
file write `h' "<nav class=toc id=toc><b>Sections</b></nav>" _n
file write `h' "<script>" _n
file write `h' "document.addEventListener('DOMContentLoaded',function(){" _n
file write `h' "  var nav=document.getElementById('toc');if(!nav)return;" _n
file write `h' "  var ol=document.createElement('ol'),cur=null,k=0;" _n
file write `h' "  document.querySelectorAll('h2,h3').forEach(function(hd){" _n
file write `h' "    if(hd.closest('nav'))return;" _n
file write `h' "    var t=hd.textContent.replace(/\s+/g,' ').trim();if(!t)return;" _n
file write `h' "    if(!hd.id){k++;hd.id='toc-'+k;}" _n
file write `h' "    var li=document.createElement('li'),a=document.createElement('a');" _n
file write `h' "    a.href='#'+hd.id;a.textContent=t;" _n
file write `h' "    a.addEventListener('click',function(){var d=hd.closest('details');while(d){d.open=true;d=d.parentElement?d.parentElement.closest('details'):null;}});" _n
file write `h' "    li.appendChild(a);" _n
file write `h' "    if(hd.tagName==='H2'||!cur){ol.appendChild(li);if(hd.tagName==='H2')cur=li;return;}" _n
file write `h' "    var ul=cur.querySelector('ul');if(!ul){ul=document.createElement('ul');cur.appendChild(ul);}" _n
file write `h' "    ul.appendChild(li);" _n
file write `h' "  });" _n
file write `h' "  if(ol.children.length)nav.appendChild(ol);else nav.style.display='none';" _n
file write `h' "});" _n
file write `h' "</script>" _n
