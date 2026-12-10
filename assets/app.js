(function () {
  "use strict";
  const form = document.getElementById("itemForm");
  const rows = document.getElementById("itemRows");
  const emptyState = document.getElementById("emptyState");
  const search = document.getElementById("search");
  const notice = document.getElementById("notice");
  const formModal = document.getElementById("formModal");
  const deleteConfirmModal = document.getElementById("deleteConfirmModal");
  const manualBookModal = document.getElementById("manualBookModal");
  const exportModal = document.getElementById("exportModal");
  const detectSpecsButton = document.getElementById("detectSpecsButton");
  const hardwareStatus = document.getElementById("hardwareStatus");
  let items = [];
  let noticeTimer;
  let detectedPcSpecs = null;
  let pendingDeleteItem = null;
  let deleteReturnFocus = null;
  let deleteInProgress = false;

  async function apiRequest(path, options) {
    const response = await fetch(path, Object.assign({ cache: "no-store" }, options || {}));
    let payload = {};
    try {
      payload = await response.json();
    } catch (error) {
      if (response.ok) throw new Error("Respons server tidak berisi JSON yang valid.");
    }
    if (!response.ok) throw new Error(payload.error || "Server mengembalikan status " + response.status + ".");
    return payload;
  }

  let itemsLoadedOnce = false;
  let itemsRequestInFlight = false;

  // Memuat data dari server. Tampilan hanya digambar ulang bila isi data benar-benar berubah,
  // sehingga pembaruan otomatis tidak mengganggu scroll, pencarian, atau fokus pengguna.
  async function loadItems(showError, silent) {
    if (itemsRequestInFlight) return;
    itemsRequestInFlight = true;
    const status = document.getElementById("storageStatus");
    try {
      const result = await apiRequest("/api/items");
      const nextItems = Array.isArray(result.items) ? result.items : [];
      const changed = JSON.stringify(nextItems) !== JSON.stringify(items);
      const firstLoad = !itemsLoadedOnce;
      itemsLoadedOnce = true;
      if (changed || firstLoad) {
        items = nextItems;
        render();
        if (changed && !firstLoad && silent) showNotice("Data diperbarui otomatis dari server.");
      }
      const time = new Date().toLocaleTimeString("id-ID", { hour: "2-digit", minute: "2-digit", second: "2-digit" });
      status.textContent = "Data tersimpan di server intranet · diperbarui " + time;
    } catch (error) {
      console.error("Gagal memuat data inventaris:", error);
      status.textContent = "Koneksi server bermasalah, mencoba lagi...";
      if (showError) showNotice("Gagal memuat data inventaris. " + error.message);
    } finally {
      itemsRequestInFlight = false;
    }
  }

  function showNotice(message) {
    notice.textContent = message;
    notice.classList.add("show");
    window.clearTimeout(noticeTimer);
    noticeTimer = window.setTimeout(function () { notice.classList.remove("show"); }, 2800);
  }

  function safeText(value) {
    return String(value == null ? "" : value).replace(/[&<>"']/g, function (char) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[char];
    });
  }

  function parsePcSpecification(model, specification) {
    const details = { name: "", model: String(model || "").trim(), processor: "", ram: "", storage: "", legacy: [] };
    String(specification || "").split(/\r?\n|;\s*(?=(?:Nama PC|PC Name|Nama Komputer|Merk\/Model PC|Model PC|Processor|Prosesor|RAM|Storage|Hard ?disk|Hardisk)\s*:)/i).forEach(function (part) {
      const value = part.trim();
      let match = value.match(/^(?:Nama PC|PC Name|Nama Komputer)\s*:\s*(.*)$/i);
      if (match) { details.name = match[1].trim(); return; }
      match = value.match(/^(?:Merk\/Model PC|Model PC)\s*:\s*(.*)$/i);
      if (match) {
        if (!details.model) details.model = match[1].trim();
        return;
      }
      match = value.match(/^(?:Processor|Prosesor)\s*:\s*(.*)$/i);
      if (match) { details.processor = match[1].trim(); return; }
      match = value.match(/^RAM\s*:\s*(.*)$/i);
      if (match) { details.ram = match[1].trim(); return; }
      match = value.match(/^(?:Storage|Hard ?disk|Hardisk(?:\/SSD)?(?:\s*\(Storage\))?)\s*:\s*(.*)$/i);
      if (match) { details.storage = match[1].trim(); return; }
      if (value) details.legacy.push(value);
    });
    return details;
  }

  function buildPcSpecification(name, processor, ram, storage, legacy) {
    return [
      name ? "Nama PC: " + name : "",
      processor ? "Processor: " + processor : "",
      ram ? "RAM: " + ram : "",
      storage ? "Storage: " + storage : "",
      legacy || ""
    ].filter(Boolean).join("\n");
  }

  function formatPcSpecification(model, specification) {
    const details = parsePcSpecification(model, specification);
    return [
      details.name ? "Nama PC: " + details.name : "",
      details.model ? "Merk/Model PC: " + details.model : "",
      details.processor ? "Processor: " + details.processor : "",
      details.ram ? "RAM: " + details.ram : "",
      details.storage ? "Storage: " + details.storage : ""
    ].concat(details.legacy).filter(Boolean).join("; ");
  }

  function isInventoryYearInput(input) {
    return input instanceof HTMLInputElement && input.type === "number" && input.min === "2005";
  }

  function validateInventoryYear(input) {
    const value = input.value.trim();
    const year = Number(value);
    const invalidFormat = input.validity.badInput ||
      (value && (!/^\d{4}$/.test(value) || !Number.isInteger(year) || year < 2005 || year > 9999));
    input.setCustomValidity(invalidFormat
      ? "Pastikan format tahun benar: isi 4 angka antara 2005-9999."
      : "");
  }

  function validateInventoryYearFields() {
    form.querySelectorAll('input[type="number"][min="2005"]').forEach(validateInventoryYear);
  }

  function hasTrackedPc(item) {
    return Boolean(item.pcModel || item.pcSpecification);
  }

  function countPeripheralUnits(item, property, legacyModel) {
    const devices = Array.isArray(item[property])
      ? item[property]
      : (item[legacyModel] ? [item[legacyModel]] : []);
    return devices.length;
  }

  function getRoomRecapRows() {
    const groups = new Map();
    items.forEach(function (item) {
      const building = String(item.building || "").trim() || "Belum diisi";
      const room = String(item.room || "").trim() || "Belum diisi";
      const key = JSON.stringify([building, room]);
      if (!groups.has(key)) {
        groups.set(key, {
          building: building,
          room: room,
          pcs: 0,
          monitors: 0,
          printers: 0,
          scanners: 0
        });
      }
      const summary = groups.get(key);
      summary.pcs += hasTrackedPc(item) ? 1 : 0;
      summary.monitors += (item.monitorModel || item.monitorYear) ? 1 : 0;
      summary.printers += countPeripheralUnits(item, "printers", "printerModel");
      summary.scanners += countPeripheralUnits(item, "scanners", "scannerModel");
    });
    return Array.from(groups.values()).sort(function (left, right) {
      return left.building.localeCompare(right.building, "id") || left.room.localeCompare(right.room, "id");
    });
  }

  function exportRoomRecapCsv() {
    const recapRows = getRoomRecapRows();
    if (recapRows.length === 0) {
      showNotice("Belum ada data untuk direkap.");
      return;
    }

    function csvCell(value) {
      return '"' + String(value == null ? "" : value).replace(/"/g, '""') + '"';
    }

    const rows = [
      ["No", "Lokasi Gedung", "Nama Ruangan", "Jumlah PC", "Jumlah Monitor", "Jumlah Printer", "Jumlah Scanner"]
    ].concat(recapRows.map(function (row, index) {
      return [index + 1, row.building, row.room, row.pcs, row.monitors, row.printers, row.scanners];
    }));
    const csv = "\ufeff" + rows.map(function (row) {
      return row.map(csvCell).join(",");
    }).join("\r\n");
    const now = new Date();
    const dateStamp = [
      now.getFullYear(),
      String(now.getMonth() + 1).padStart(2, "0"),
      String(now.getDate()).padStart(2, "0")
    ].join("");
    const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" }));
    const link = document.createElement("a");
    link.href = url;
    link.download = "rekap-inventaris-ruangan-" + dateStamp + ".csv";
    document.body.appendChild(link);
    link.click();
    link.remove();
    window.setTimeout(function () { URL.revokeObjectURL(url); }, 0);
    showNotice("Rekap ruangan berhasil diunduh.");
  }

  function render() {
    const buildingFilter = document.getElementById("buildingFilter");
    const roomFilter = document.getElementById("roomFilter");
    const conditionFilter = document.getElementById("conditionFilter");
    const selectedBuilding = buildingFilter.value;
    const configuredBuildings = Array.from(document.getElementById("building").options)
      .filter(function (option) { return !option.disabled && option.value.trim(); })
      .map(function (option) { return option.value.trim(); });
    const additionalBuildings = Array.from(new Set(items.map(function (item) {
      return String(item.building || "").trim();
    }).filter(function (building) {
      return building && !configuredBuildings.includes(building);
    }))).sort(function (left, right) {
      return left.localeCompare(right, "id");
    });
    const buildings = configuredBuildings.concat(additionalBuildings);
    buildingFilter.innerHTML = '<option value="">Semua gedung</option>' + buildings.map(function (building) {
      return '<option value="' + safeText(building) + '">' + safeText(building) + '</option>';
    }).join("");
    if (buildings.includes(selectedBuilding)) buildingFilter.value = selectedBuilding;

    const selectedBuildingFilter = buildingFilter.value;
    const rooms = Array.from(new Set(items.filter(function (item) {
      return !selectedBuildingFilter || String(item.building || "").trim() === selectedBuildingFilter;
    }).map(function (item) {
      return String(item.room || "").trim();
    }).filter(Boolean))).sort(function (left, right) {
      return left.localeCompare(right, "id");
    });
    const selectedRoom = roomFilter.value;
    roomFilter.innerHTML = '<option value="">Semua ruangan</option>' + rooms.map(function (room) {
      return '<option value="' + safeText(room) + '">' + safeText(room) + '</option>';
    }).join("");
    if (rooms.includes(selectedRoom)) roomFilter.value = selectedRoom;

    const conditions = Array.from(new Set(items.map(function (item) {
      return String(item.condition || "").trim();
    }).filter(Boolean))).sort(function (left, right) {
      return left.localeCompare(right, "id");
    });
    const selectedCondition = conditionFilter.value;
    conditionFilter.innerHTML = '<option value="">Semua kondisi</option>' + conditions.map(function (condition) {
      return '<option value="' + safeText(condition) + '">' + safeText(condition) + '</option>';
    }).join("");
    if (conditions.includes(selectedCondition)) conditionFilter.value = selectedCondition;

    const query = search.value.trim().toLocaleLowerCase("id");
    const selectedRoomFilter = roomFilter.value;
    const selectedConditionFilter = conditionFilter.value;
    const visibleItems = items.filter(function (item) {
      const printerText = Array.isArray(item.printers) ? item.printers.map(function (printer) {
        return [printer.model, printer.year, printer.condition].join(" ");
      }).join(" ") : "";
      const text = [
        item.building, item.room, item.pcModel, item.pcYear, item.pcSpecification,
        item.monitorModel, item.monitorYear, printerText,
        (Array.isArray(item.scanners) ? item.scanners : []).map(function (scanner) {
          return [scanner.model, scanner.year, scanner.condition].join(" ");
        }).join(" "), item.scannerModel, item.scannerYear, item.condition, item.notes
      ].join(" ").toLocaleLowerCase("id");
      const matchesSearch = !query || text.includes(query);
      const matchesBuilding = !selectedBuildingFilter || String(item.building || "").trim() === selectedBuildingFilter;
      const matchesRoom = !selectedRoomFilter || String(item.room || "").trim() === selectedRoomFilter;
      const matchesCondition = !selectedConditionFilter || String(item.condition || "").trim() === selectedConditionFilter;
      return matchesSearch && matchesBuilding && matchesRoom && matchesCondition;
    });

    function deviceText(model, year, specification) {
      if (!model && !specification) return "-";
      const details = [model, year ? "Tahun " + year : "", specification].filter(Boolean);
      return details.map(safeText).join("<br>");
    }

    function printerText(printers) {
      if (!Array.isArray(printers) || printers.length === 0) return "Tidak";
      return printers.map(function (printer, index) {
        const details = [
          printer.model,
          printer.year ? "Tahun " + printer.year : "",
          printer.condition ? "Kondisi " + printer.condition : ""
        ].filter(Boolean).join(" · ");
        return "<div><strong>Printer " + (index + 1) + ":</strong> " + safeText(details || "Belum diisi") + "</div>";
      }).join("");
    }

    function scannerText(scanners) {
      if (!Array.isArray(scanners) || scanners.length === 0) return "Tidak";
      return scanners.map(function (scanner, index) {
        const details = [
          scanner.model,
          scanner.year ? "Tahun " + scanner.year : "",
          scanner.condition ? "Kondisi " + scanner.condition : ""
        ].filter(Boolean).join(" · ");
        return "<div><strong>Scanner " + (index + 1) + ":</strong> " + safeText(details || "Belum diisi") + "</div>";
      }).join("");
    }

    rows.innerHTML = visibleItems.map(function (item, index) {
      const location = [item.building, item.room].filter(Boolean).join(" · ");
      return "<tr>" +
        "<td>" + safeText(item.no || index + 1) + "</td>" +
        '<td><div class="item-name">' + safeText(location || "-") + "</div></td>" +
        "<td>" + deviceText("", item.pcYear, formatPcSpecification(item.pcModel, item.pcSpecification)) + "</td>" +
        "<td>" + deviceText(item.monitorModel, item.monitorYear) + "</td>" +
        "<td>" + printerText(item.printers) + "</td>" +
        "<td>" + scannerText(Array.isArray(item.scanners) ? item.scanners : (item.scannerModel ? [{ model: item.scannerModel, year: item.scannerYear }] : [])) + "</td>" +
        '<td><span class="condition" data-condition="' + safeText(item.condition) + '">' + safeText(item.condition) + "</span></td>" +
        '<td class="item-code">' + safeText(item.notes || "-") + "</td>" +
        '<td><div class="row-actions">' +
          '<button class="icon-button qr" type="button" data-action="qr" data-id="' + safeText(item.id) + '" aria-label="Generate QR Code data nomor ' + safeText(item.no || index + 1) + '" title="Generate QR Code"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3V3zm2 2v4h4V5H5zm8-2h8v8h-8V3zm2 2v4h4V5h-4zM3 13h8v8H3v-8zm2 2v4h4v-4H5zm10-2h2v2h-2v-2zm-2 2h2v2h-2v-2zm4 0h4v2h-4v-2zm-4 4h2v2h-2v-2zm2-2h2v2h-2v-2zm2 2h2v2h-2v-2zm2-2h2v2h-2v-2z"/></svg></button>' +
          '<button class="icon-button" type="button" data-action="edit" data-id="' + safeText(item.id) + '" aria-label="Edit data nomor ' + safeText(item.no || index + 1) + '" title="Edit">✎</button>' +
          '<button class="icon-button delete" type="button" data-action="delete" data-id="' + safeText(item.id) + '" aria-label="Hapus data nomor ' + safeText(item.no || index + 1) + '" title="Hapus">×</button>' +
        "</div></td></tr>";
    }).join("");

    emptyState.hidden = visibleItems.length > 0;
    rows.parentElement.hidden = visibleItems.length === 0;
    emptyState.querySelector("strong").textContent = items.length === 0 ? "Belum ada data inventaris" : "Data tidak ditemukan";
    emptyState.querySelector("p").textContent = items.length === 0
      ? "Tambahkan data pertama melalui formulir."
      : "Coba ubah kata pencarian atau filter gedung, ruangan, dan kondisi.";

    const trackedPcs = items.filter(hasTrackedPc);
    document.getElementById("totalUnits").textContent = trackedPcs.length.toLocaleString("id-ID");
    document.getElementById("goodUnits").textContent = trackedPcs.filter(function (item) {
      return String(item.condition || "").trim().toLocaleLowerCase("id") === "baik";
    }).length.toLocaleString("id-ID");
    document.getElementById("lightDamageUnits").textContent = trackedPcs.filter(function (item) {
      return String(item.condition || "").trim().toLocaleLowerCase("id") === "perlu perbaikan";
    }).length.toLocaleString("id-ID");
    document.getElementById("heavyDamageUnits").textContent = trackedPcs.filter(function (item) {
      return String(item.condition || "").trim().toLocaleLowerCase("id") === "rusak";
    }).length.toLocaleString("id-ID");
    document.getElementById("buildingSummary").innerHTML = buildings.map(function (building) {
      const buildingItems = items.filter(function (item) {
        return String(item.building || "").trim() === building;
      });
      const pcCount = buildingItems.filter(hasTrackedPc).length;
      return '<button class="building-summary-item" type="button" data-building="' + safeText(building) + '" aria-label="Filter data untuk gedung ' + safeText(building) + '">' +
        '<span class="building-summary-name">' + safeText(building) + '</span>' +
        '<span class="building-summary-pc">' + pcCount.toLocaleString("id-ID") + ' PC</span>' +
        "</button>";
    }).join("");
    const recapRows = getRoomRecapRows();
    document.getElementById("roomRecapRows").innerHTML = recapRows.length
      ? recapRows.map(function (row, index) {
        return "<tr>" +
          "<td>" + (index + 1).toLocaleString("id-ID") + "</td>" +
          "<td>" + safeText(row.building) + "</td>" +
          "<td>" + safeText(row.room) + "</td>" +
          "<td>" + row.pcs.toLocaleString("id-ID") + "</td>" +
          "<td>" + row.monitors.toLocaleString("id-ID") + "</td>" +
          "<td>" + row.printers.toLocaleString("id-ID") + "</td>" +
          "<td>" + row.scanners.toLocaleString("id-ID") + "</td>" +
          "</tr>";
      }).join("")
      : '<tr><td class="room-recap-empty" colspan="7">Belum ada data untuk direkap. Tambahkan data inventaris pada formulir di bawah.</td></tr>';
    document.getElementById("resultCount").textContent = visibleItems.length.toLocaleString("id-ID") + " dari " + items.length.toLocaleString("id-ID") + " data";
  }

  function resetForm() {
    form.reset();
    populateBuildingFields("", "");
    validateInventoryYearFields();
    document.getElementById("editId").value = "";
    document.getElementById("printerFieldsContainer").innerHTML = "";
    document.getElementById("printerFields").hidden = true;
    document.getElementById("printerCountField").hidden = true;
    document.getElementById("scannerFieldsContainer").innerHTML = "";
    document.getElementById("scannerFields").hidden = true;
    document.getElementById("scannerCountField").hidden = true;
    document.getElementById("formTitle").textContent = "Tambah data inventaris";
    document.getElementById("submitButton").textContent = "＋ Simpan data";
    document.getElementById("cancelEdit").hidden = true;
  }

  function openFormModal() {
    formModal.hidden = false;
    document.body.style.overflow = "hidden";
    document.getElementById("building").focus();
  }

  function closeFormModal() {
    formModal.hidden = true;
    document.body.style.overflow = "";
    resetForm();
    document.getElementById("openFormButton").focus();
  }

  document.getElementById("openFormButton").addEventListener("click", function () {
    resetForm();
    openFormModal();
    if (detectedPcSpecs) {
      applyPcSpecs(detectedPcSpecs, false);
      if (!("monitorModel" in detectedPcSpecs) && !detectSpecsButton.disabled) {
        detectPcSpecs(false, true, true, false);
      }
    } else if (!detectSpecsButton.disabled) {
      detectPcSpecs(false, true, true, false);
    }
  });
  document.getElementById("closeFormButton").addEventListener("click", closeFormModal);
  formModal.addEventListener("click", function (event) {
    if (event.target === formModal) closeFormModal();
  });
  document.addEventListener("keydown", function (event) {
    if (formModal.hidden) return;
    if (event.key === "Escape") {
      closeFormModal();
      return;
    }
    if (event.key === "Tab") {
      const focusable = Array.from(formModal.querySelectorAll("button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled])"))
        .filter(function (element) { return !element.closest("[hidden]"); });
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    }
  });

  const ROOMS_BY_BUILDING = {
    "POLIKLINIK": [
      "MAWAR", "THT", "GIGI", "OBGYN", "BEDAH", "JANTUNG 2", "BEDAH SARAF", "SARAF",
      "ANAK 1", "JANTUNG 1", "DALAM1", "DALAM2", "GERIATRI", "KULIT", "FISIOTERAPI",
      "ANAK 2", "REHAB MEDIK", "ORTHOPEDI", "MELATI", "DOTS", "THALASEMIA",
      "HEMODIALISA", "TB RO", "IGD"
    ],
    "RUANG RAWAT INAP": [
      "GINCU 1", "GINCU 2", "GINCU 3", "GINCU 4", "NICU", "MANALAGI 1", "MANALAGI 2",
      "CENGKIR 1", "CENGKIR 2", "CENGKIR 3", "ARUMANIS", "KK1", "KK2", "KK3", "GOLEK"
    ],
    "FARMASI": [
      "DEPO RANAP", "DEPO RAJAL", "DEPO IGD", "DEPO GUDANG", "DEPO IBS"
    ],
    "UNIT": [
      "JKN", "PMKP", "PKRS", "KOMPER", "KOMDIK", "IPSRS", "RT", "IT", "GIZI", "LAUNDRY", "PPI"
    ],
    "KASIR": [
      "KASIR RAJAL", "KASIR RANAP"
    ],
    "PENDAFTARAN": [
      "PENDAFTARAN RANAP", "PENDAFTARAN IGD", "PENDAFTARAN RAJAL & APM", "MEDREK KANTOR"
    ],
    "MANAGEMEN": [
      "DIREKTUR", "WADIRUM YAN KEU", "UMPEG & DIKLAT", "PPH", "KEUANGAN",
      "PENUNJANG MEDIK", "PELAYANAN MEDIK", "BIDANG PERAWATAN"
    ],
    "PENUNJANG MEDIK": [
      "IBS & RR", "LAB CENTRAL", "LAB IGD", "LAB PA", "CSSD", "CATH LAB",
      "RADIOLOGI SENTRAL", "RADIOLOGI IGD"
    ],
    "LAINYA": [
      "SECURITY", "AMBULANS", "MORTUARY"
    ]
  };

  function populateRoomFields(buildingValue, roomValue) {
    const roomField = document.getElementById("room");
    const building = String(buildingValue || "").trim();
    const room = String(roomValue || "").trim();
    const configuredRooms = ROOMS_BY_BUILDING[building] || [];
    roomField.innerHTML = "";

    if (!building) {
      const placeholder = document.createElement("option");
      placeholder.value = "";
      placeholder.textContent = "Pilih lokasi gedung dahulu";
      placeholder.disabled = true;
      placeholder.selected = true;
      roomField.appendChild(placeholder);
      roomField.value = "";
      roomField.disabled = true;
      return;
    }

    const placeholder = document.createElement("option");
    placeholder.value = "";
    placeholder.textContent = "Pilih ruangan";
    placeholder.disabled = true;
    placeholder.selected = !room;
    roomField.appendChild(placeholder);

    configuredRooms.forEach(function (roomName) {
      const option = document.createElement("option");
      option.value = roomName;
      option.textContent = roomName;
      roomField.appendChild(option);
    });

    if (room && !configuredRooms.includes(room)) {
      const legacyOption = document.createElement("option");
      legacyOption.value = room;
      legacyOption.textContent = room;
      legacyOption.dataset.legacy = "true";
      roomField.appendChild(legacyOption);
    }

    roomField.disabled = false;
    roomField.value = room;
  }

  function populateBuildingFields(buildingValue, roomValue) {
    const buildingField = document.getElementById("building");
    buildingField.querySelectorAll('option[data-legacy="true"]').forEach(function (option) {
      option.remove();
    });
    const building = String(buildingValue || "").trim();
    const hasOption = Array.from(buildingField.options).some(function (option) {
      return option.value === building;
    });
    if (building && !hasOption) {
      const legacyOption = document.createElement("option");
      legacyOption.value = building;
      legacyOption.textContent = building;
      legacyOption.dataset.legacy = "true";
      buildingField.appendChild(legacyOption);
    }
    buildingField.value = building;
    populateRoomFields(building, roomValue);
  }

  document.getElementById("building").addEventListener("change", function () {
    populateRoomFields(this.value, "");
  });

  function peripheralConditionOptions(selected) {
    return [
      ["", "Pilih kondisi"], ["Baik", "Baik"],
      ["Perlu Perbaikan", "Perlu Perbaikan"], ["Rusak", "Rusak"],
      ["Belum diisi", "Belum diisi (data lama)"]
    ].map(function (option) {
      return '<option value="' + safeText(option[0]) + '"' +
        (option[0] === selected ? " selected" : "") + ">" +
        safeText(option[1]) + "</option>";
    }).join("");
  }

  function collectPrinterValues() {
    const values = [];
    for (let index = 1; index <= 5; index++) {
      const model = document.getElementById("printerModel" + index);
      const year = document.getElementById("printerYear" + index);
      values.push({
        model: model ? model.value : "",
        year: year ? year.value : "",
        condition: document.getElementById("printerCondition" + index)
          ? document.getElementById("printerCondition" + index).value
          : ""
      });
    }
    return values;
  }

  function updatePrinterFields(previousValues) {
    const hasPrinters = document.getElementById("hasPrinters").value === "ya";
    const countField = document.getElementById("printerCountField");
    const fields = document.getElementById("printerFields");
    const container = document.getElementById("printerFieldsContainer");
    countField.hidden = !hasPrinters;
    fields.hidden = !hasPrinters;
    if (!hasPrinters) {
      container.innerHTML = "";
      return;
    }

    const count = Number(document.getElementById("printerCount").value);
    const values = previousValues || collectPrinterValues();
    container.innerHTML = Array.from({ length: count }, function (_, index) {
      const number = index + 1;
      const printer = values[index] || {};
      const year = printer.year || "";
      return '<section class="device-entry" aria-labelledby="printerTitle' + number + '">' +
        '<h3 id="printerTitle' + number + '">Printer ' + number + '</h3>' +
        '<div class="field"><label for="printerModel' + number + '">Model</label>' +
          '<input id="printerModel' + number + '" name="printerModel' + number + '" maxlength="120" placeholder="Model printer ' + number + '" value="' + safeText(printer.model || "") + '"></div>' +
        '<div class="field"><label for="printerYear' + number + '">Tahun inventaris</label>' +
          '<input id="printerYear' + number + '" name="printerYear' + number + '" type="number" min="2005" max="9999" step="1" placeholder="2026" value="' + safeText(year) + '"></div>' +
        '<div class="field full"><label for="printerCondition' + number + '">Kondisi barang</label>' +
          '<select id="printerCondition' + number + '" name="printerCondition' + number + '" required>' +
            peripheralConditionOptions(printer.condition || "") + "</select></div>" +
      "</section>";
    }).join("");
    validateInventoryYearFields();
  }

  document.getElementById("hasPrinters").addEventListener("change", function () { updatePrinterFields(); });
  document.getElementById("printerCount").addEventListener("change", function () {
    const previousValues = collectPrinterValues();
    updatePrinterFields(previousValues);
  });

  function collectScannerValues() {
    const values = [];
    for (let index = 1; index <= 5; index++) {
      const model = document.getElementById("scannerModel" + index);
      const year = document.getElementById("scannerYear" + index);
      values.push({
        model: model ? model.value : "",
        year: year ? year.value : "",
        condition: document.getElementById("scannerCondition" + index)
          ? document.getElementById("scannerCondition" + index).value
          : ""
      });
    }
    return values;
  }

  function updateScannerFields(previousValues) {
    const hasScanners = document.getElementById("hasScanners").value === "ya";
    const countField = document.getElementById("scannerCountField");
    const fields = document.getElementById("scannerFields");
    const container = document.getElementById("scannerFieldsContainer");
    countField.hidden = !hasScanners;
    fields.hidden = !hasScanners;
    if (!hasScanners) {
      container.innerHTML = "";
      return;
    }

    const count = Number(document.getElementById("scannerCount").value);
    const values = previousValues || collectScannerValues();
    container.innerHTML = Array.from({ length: count }, function (_, index) {
      const number = index + 1;
      const scanner = values[index] || {};
      const year = scanner.year || "";
      return '<section class="device-entry" aria-labelledby="scannerTitle' + number + '">' +
        '<h3 id="scannerTitle' + number + '">Scanner ' + number + '</h3>' +
        '<div class="field"><label for="scannerModel' + number + '">Model</label>' +
          '<input id="scannerModel' + number + '" name="scannerModel' + number + '" maxlength="120" placeholder="Model scanner ' + number + '" value="' + safeText(scanner.model || "") + '"></div>' +
        '<div class="field"><label for="scannerYear' + number + '">Tahun inventaris</label>' +
          '<input id="scannerYear' + number + '" name="scannerYear' + number + '" type="number" min="2005" max="9999" step="1" placeholder="2026" value="' + safeText(year) + '"></div>' +
        '<div class="field full"><label for="scannerCondition' + number + '">Kondisi barang</label>' +
          '<select id="scannerCondition' + number + '" name="scannerCondition' + number + '" required>' +
            peripheralConditionOptions(scanner.condition || "") + "</select></div>" +
      "</section>";
    }).join("");
    validateInventoryYearFields();
  }

  document.getElementById("hasScanners").addEventListener("change", function () { updateScannerFields(); });
  document.getElementById("scannerCount").addEventListener("change", function () {
    const previousValues = collectScannerValues();
    updateScannerFields(previousValues);
  });

  form.addEventListener("input", function (event) {
    if (isInventoryYearInput(event.target)) validateInventoryYear(event.target);
  });
  form.addEventListener("change", function (event) {
    if (isInventoryYearInput(event.target)) validateInventoryYear(event.target);
  });
  form.addEventListener("click", function (event) {
    if (event.target === document.getElementById("submitButton")) validateInventoryYearFields();
  });

  form.addEventListener("submit", async function (event) {
    event.preventDefault();
    const data = new FormData(form);
    const editId = document.getElementById("editId").value;
    function optionalYear(name) {
      const value = String(data.get(name)).trim();
      return value ? Number(value) : "";
    }
    const printers = [];
    const printerCount = data.get("hasPrinters") === "ya" ? Number(data.get("printerCount")) : 0;
    for (let index = 1; index <= printerCount; index++) {
      printers.push({
        model: String(data.get("printerModel" + index) || "").trim(),
        year: optionalYear("printerYear" + index),
        condition: String(data.get("printerCondition" + index) || "")
      });
    }
    const scanners = [];
    const scannerCount = data.get("hasScanners") === "ya" ? Number(data.get("scannerCount")) : 0;
    for (let index = 1; index <= scannerCount; index++) {
      scanners.push({
        model: String(data.get("scannerModel" + index) || "").trim(),
        year: optionalYear("scannerYear" + index),
        condition: String(data.get("scannerCondition" + index) || "")
      });
    }

    const item = {
      id: editId || (window.crypto && crypto.randomUUID ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(16).slice(2)),
      building: String(data.get("building")).trim(),
      room: String(data.get("room")).trim(),
      pcName: String(data.get("pcName") || "").trim(),
      pcModel: String(data.get("pcModel") || "").trim(),
      pcYear: optionalYear("pcYear"),
      pcProcessor: String(data.get("pcProcessor") || "").trim(),
      pcRam: String(data.get("pcRam") || "").trim(),
      pcStorage: String(data.get("pcStorage") || "").trim(),
      pcSpecification: buildPcSpecification(
        String(data.get("pcName") || "").trim(),
        String(data.get("pcProcessor") || "").trim(),
        String(data.get("pcRam") || "").trim(),
        String(data.get("pcStorage") || "").trim(),
        String(data.get("legacyPcSpecification") || "").trim()
      ),
      monitorModel: String(data.get("monitorModel")).trim(),
      monitorYear: optionalYear("monitorYear"),
      printers: printers,
      scanners: scanners,
      condition: String(data.get("condition")),
      notes: String(data.get("notes")).trim()
    };

    const submitButton = document.getElementById("submitButton");
    submitButton.disabled = true;
    try {
      const result = await apiRequest("/api/items", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(item)
      });
      items = Array.isArray(result.items) ? result.items : [];
      closeFormModal();
      render();
      showNotice(editId ? "Perubahan data berhasil disimpan." : "Data inventaris berhasil ditambahkan.");
    } catch (error) {
      console.error("Gagal menyimpan data inventaris:", error);
      showNotice("Gagal menyimpan data. " + error.message);
    } finally {
      submitButton.disabled = false;
    }
  });

  document.getElementById("cancelEdit").addEventListener("click", closeFormModal);
  search.addEventListener("input", render);
  document.getElementById("buildingFilter").addEventListener("change", render);
  document.getElementById("roomFilter").addEventListener("change", render);
  document.getElementById("conditionFilter").addEventListener("change", render);
  document.getElementById("exportRoomRecapButton").addEventListener("click", exportRoomRecapCsv);
  document.getElementById("buildingSummary").addEventListener("click", function (event) {
    const buildingButton = event.target.closest("[data-building]");
    if (!buildingButton) return;
    document.getElementById("buildingFilter").value = buildingButton.dataset.building;
    document.getElementById("roomFilter").value = "";
    render();
    document.querySelector(".list-card").scrollIntoView({ behavior: "smooth", block: "start" });
  });

  function applyPcSpecs(specs, overwrite) {
    const fields = [
      ["pcName", specs.machineName],
      ["pcModel", specs.model],
      ["pcProcessor", specs.processor],
      ["pcRam", specs.ram],
      ["pcStorage", specs.hardDisk],
      ["monitorModel", specs.monitorModel]
    ];
    fields.forEach(function (field) {
      const input = document.getElementById(field[0]);
      const value = typeof field[1] === "string" ? field[1].trim() : "";
      if (value && (overwrite || !input.value.trim())) input.value = value;
    });
    const detected = [
      specs.machineName ? "nama PC" : "",
      specs.model ? "merk/model PC" : "",
      specs.processor || specs.ram || specs.hardDisk ? "spesifikasi PC" : "",
      specs.monitorModel ? "monitor" : ""
    ].filter(Boolean);
    return detected;
  }

  async function detectPcSpecs(notify, applyToForm, onlyNewItem, overwrite) {
    detectSpecsButton.disabled = true;
    detectSpecsButton.textContent = "Mendeteksi spesifikasi...";
    hardwareStatus.dataset.state = "checking";
    hardwareStatus.textContent = "Mendeteksi spesifikasi PC...";
    try {
      let response = null;
      let specs = null;
      let detectionError = null;

      // Detektor lokal pada client membaca hardware komputer yang membuka browser.
      for (let attempt = 0; attempt < 4 && (!response || !response.ok); attempt++) {
        try {
          response = await fetch("http://127.0.0.1:8766/api/specs", { cache: "no-store" });
          specs = await response.json();
          if (response.ok) break;
        } catch (error) {
          detectionError = error;
          if (attempt < 3) await new Promise(function (resolve) { window.setTimeout(resolve, 750); });
        }
      }

      // Jika dibuka langsung dari server atau detektor client belum tersedia
      // (atau detektor lokal versi lama belum mengirim monitorModel),
      // gunakan endpoint bawaan server sebagai fallback/pelengkap.
      if (!response || !response.ok || (specs && typeof specs.monitorModel !== "string")) {
        try {
          const endpoint = window.location.protocol === "file:"
            ? "http://127.0.0.1:8765/api/specs"
            : "/api/specs";
          const serverResponse = await fetch(endpoint, { cache: "no-store" });
          const serverSpecs = await serverResponse.json();
          if (serverResponse.ok && serverSpecs) {
            if (!response || !response.ok) {
              response = serverResponse;
              specs = serverSpecs;
              detectionError = null;
            } else if (typeof serverSpecs.monitorModel === "string") {
              specs.monitorModel = serverSpecs.monitorModel;
            }
          }
        } catch (error) {
          detectionError = detectionError || error;
        }
      }

      if (!response || !response.ok) {
        throw new Error((specs && specs.error) || (detectionError && detectionError.message) || "Server deteksi tidak tersedia.");
      }
      const currentSpecs = {
        machineName: typeof specs.machineName === "string" ? specs.machineName : "",
        model: typeof specs.model === "string" ? specs.model : "",
        ram: typeof specs.ram === "string" ? specs.ram : "",
        hardDisk: typeof specs.hardDisk === "string" ? specs.hardDisk : "",
        processor: typeof specs.processor === "string" ? specs.processor : "",
        monitorModel: typeof specs.monitorModel === "string" ? specs.monitorModel : ""
      };
      const detected = [
        currentSpecs.machineName ? "nama PC" : "",
        currentSpecs.model ? "model PC" : "",
        currentSpecs.ram || currentSpecs.hardDisk || currentSpecs.processor ? "spesifikasi PC" : "",
        currentSpecs.monitorModel ? "monitor" : ""
      ].filter(Boolean);
      if (detected.length === 0) throw new Error("Spesifikasi perangkat tidak berhasil dibaca.");
      detectedPcSpecs = currentSpecs;
      hardwareStatus.dataset.state = "ready";
      hardwareStatus.textContent = currentSpecs.monitorModel
        ? "Nama PC, spesifikasi, dan monitor terdeteksi."
        : "Nama PC dan spesifikasi terdeteksi.";
      const editId = document.getElementById("editId").value;
      if (applyToForm && !formModal.hidden && (!onlyNewItem || !editId)) {
        applyPcSpecs(currentSpecs, overwrite);
      }
      if (notify) showNotice("Berhasil mendeteksi: " + detected.join(", ") + ".");
    } catch (error) {
      console.warn("Gagal mendeteksi spesifikasi PC:", error);
      hardwareStatus.dataset.state = "error";
      const message = window.location.protocol === "file:"
        ? "Buka aplikasi melalui server dan jalankan client-web\\INVENTARIS_WEB_CLIENT.bat, atau isi spesifikasi secara manual."
        : "Spesifikasi belum tersedia: " + error.message;
      hardwareStatus.textContent = "Spesifikasi PC belum terdeteksi. " + message;
      if (notify) showNotice("Deteksi PC gagal. " + message);
    } finally {
      detectSpecsButton.disabled = false;
      detectSpecsButton.textContent = "⌕ Deteksi spesifikasi PC ini";
    }
  }

  detectSpecsButton.addEventListener("click", function () { detectPcSpecs(true, true, false, true); });

  function openDeleteConfirm(item, trigger) {
    pendingDeleteItem = item;
    deleteReturnFocus = trigger;
    const location = [item.building, item.room].filter(Boolean).join(" / ");
    document.getElementById("deleteConfirmDetails").textContent =
      "Data nomor " + (item.no || "-") + (location ? " · " + location : "");
    const errorMessage = document.getElementById("deleteConfirmError");
    errorMessage.textContent = "";
    errorMessage.hidden = true;
    deleteInProgress = false;
    deleteConfirmModal.hidden = false;
    document.body.style.overflow = "hidden";
    document.getElementById("cancelDeleteButton").focus();
  }

  function closeDeleteConfirm() {
    if (deleteInProgress) return;
    deleteConfirmModal.hidden = true;
    document.body.style.overflow = "";
    pendingDeleteItem = null;
    const returnFocus = deleteReturnFocus;
    deleteReturnFocus = null;
    if (returnFocus && document.contains(returnFocus)) returnFocus.focus();
    else search.focus();
  }

  async function confirmDeletePendingItem() {
    if (!pendingDeleteItem || deleteInProgress) return;
    const item = pendingDeleteItem;
    const confirmButton = document.getElementById("confirmDeleteButton");
    const cancelButton = document.getElementById("cancelDeleteButton");
    const errorMessage = document.getElementById("deleteConfirmError");
    deleteInProgress = true;
    confirmButton.disabled = true;
    cancelButton.disabled = true;
    confirmButton.textContent = "Menghapus...";
    errorMessage.hidden = true;
    try {
      const result = await apiRequest("/api/items/" + encodeURIComponent(item.id), { method: "DELETE" });
      items = Array.isArray(result.items) ? result.items : [];
      if (document.getElementById("editId").value === item.id) closeFormModal();
      render();
      deleteInProgress = false;
      closeDeleteConfirm();
      showNotice("Data inventaris berhasil dihapus.");
    } catch (error) {
      console.error("Gagal menghapus data inventaris:", error);
      errorMessage.textContent = "Gagal menghapus data. " + error.message;
      errorMessage.hidden = false;
    } finally {
      deleteInProgress = false;
      confirmButton.disabled = false;
      cancelButton.disabled = false;
      confirmButton.textContent = "Ya, hapus data";
    }
  }

  document.getElementById("cancelDeleteButton").addEventListener("click", closeDeleteConfirm);
  document.getElementById("confirmDeleteButton").addEventListener("click", confirmDeletePendingItem);
  deleteConfirmModal.addEventListener("click", function (event) {
    if (event.target === deleteConfirmModal) closeDeleteConfirm();
  });
  document.addEventListener("keydown", function (event) {
    if (deleteConfirmModal.hidden) return;
    if (event.key === "Escape") {
      closeDeleteConfirm();
      return;
    }
    if (event.key === "Tab") {
      if (deleteInProgress) {
        event.preventDefault();
        return;
      }
      const focusable = Array.from(deleteConfirmModal.querySelectorAll("button:not([disabled])"));
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    }
  });

  rows.addEventListener("click", function (event) {
    const button = event.target.closest("button[data-action]");
    if (!button) return;
    const item = items.find(function (entry) { return entry.id === button.dataset.id; });
    if (!item) return;
    if (button.dataset.action === "edit") {
      document.getElementById("editId").value = item.id;
      populateBuildingFields(item.building, item.room);
      const pcDetails = parsePcSpecification(item.pcModel, item.pcSpecification);
      document.getElementById("pcName").value = pcDetails.name;
      document.getElementById("pcModel").value = pcDetails.model;
      document.getElementById("pcProcessor").value = pcDetails.processor;
      document.getElementById("pcRam").value = pcDetails.ram;
      document.getElementById("pcStorage").value = pcDetails.storage;
      document.getElementById("legacyPcSpecification").value = pcDetails.legacy.join("; ");
      ["pcYear", "monitorModel", "monitorYear",
        "condition", "notes"].forEach(function (key) {
        const value = item[key];
        document.getElementById(key).value = value == null || value === 0 ? "" : value;
      });
      const printers = Array.isArray(item.printers) ? item.printers : [];
      document.getElementById("hasPrinters").value = printers.length > 0 ? "ya" : "tidak";
      document.getElementById("printerCount").value = String(Math.max(1, Math.min(5, printers.length)));
      updatePrinterFields([]);
      printers.forEach(function (printer, index) {
        const number = index + 1;
        document.getElementById("printerModel" + number).value = printer.model || "";
        document.getElementById("printerYear" + number).value = printer.year || "";
        document.getElementById("printerCondition" + number).value = printer.condition || "Belum diisi";
      });
      const scanners = Array.isArray(item.scanners) ? item.scanners : (item.scannerModel ? [{ model: item.scannerModel, year: item.scannerYear, condition: "Belum diisi" }] : []);
      document.getElementById("hasScanners").value = scanners.length > 0 ? "ya" : "tidak";
      document.getElementById("scannerCount").value = String(Math.max(1, Math.min(5, scanners.length)));
      updateScannerFields([]);
      scanners.forEach(function (scanner, index) {
        const number = index + 1;
        document.getElementById("scannerModel" + number).value = scanner.model || "";
        document.getElementById("scannerYear" + number).value = scanner.year || "";
        document.getElementById("scannerCondition" + number).value = scanner.condition || "Belum diisi";
      });
      validateInventoryYearFields();
      document.getElementById("formTitle").textContent = "Edit data inventaris";
      document.getElementById("submitButton").textContent = "Simpan perubahan";
      document.getElementById("cancelEdit").hidden = false;
      openFormModal();
    } else if (button.dataset.action === "delete") {
      openDeleteConfirm(item, button);
    } else if (button.dataset.action === "qr") {
      openQrModal(item, button);
    }
  });

  // ===== QR Code =====
  const qrModal = document.getElementById("qrModal");
  const qrCanvas = document.getElementById("qrCanvas");
  let qrReturnFocus = null;
  let qrCaption = [];
  let qrReady = false;

  function qrDeviceLine(model, year, extra) {
    return [model, year ? "Tahun " + year : "", extra].filter(Boolean).join(", ");
  }

  function buildQrText(item) {
    const location = [item.building, item.room].filter(Boolean).join(" / ");
    const pc = qrDeviceLine("", item.pcYear, formatPcSpecification(item.pcModel, item.pcSpecification));
    const printers = Array.isArray(item.printers) ? item.printers : [];
    const scanners = Array.isArray(item.scanners) ? item.scanners : (item.scannerModel ? [{ model: item.scannerModel, year: item.scannerYear }] : []);
    function list(label, devices) {
      if (!devices.length) return label + ": Tidak";
      return devices.map(function (device, index) {
        return label + (devices.length > 1 ? " " + (index + 1) : "") + ": " +
          (qrDeviceLine(device.model, device.year, device.condition ? "Kondisi " + device.condition : "") || "-");
      }).join("\n");
    }
    return [
      "INVENTARIS TIM IT",
      "No: " + (item.no || "-"),
      "Lokasi: " + (location || "-"),
      "PC: " + (pc || "-"),
      "Monitor: " + (qrDeviceLine(item.monitorModel, item.monitorYear) || "-"),
      list("Printer", printers),
      list("Scanner", scanners),
      "Kondisi: " + (item.condition || "-"),
      "Catatan: " + (item.notes || "-")
    ].join("\n");
  }

  function makeQr(text) {
    qrcode.stringToBytes = qrcode.stringToBytesFuncs["UTF-8"];
    const levels = ["M", "L"];
    let lastError;
    for (let i = 0; i < levels.length; i++) {
      try {
        const qr = qrcode(0, levels[i]);
        qr.addData(text, "Byte");
        qr.make();
        return qr;
      } catch (error) { lastError = error; }
    }
    throw lastError;
  }

  function wrapCanvasText(ctx, text, maxWidth) {
    const words = String(text).split(/\s+/);
    const lines = [];
    let line = "";
    words.forEach(function (word) {
      const test = line ? line + " " + word : word;
      if (line && ctx.measureText(test).width > maxWidth) { lines.push(line); line = word; }
      else line = test;
    });
    if (line) lines.push(line);
    return lines;
  }

  function drawQr(qr, caption) {
    const ctx = qrCanvas.getContext("2d");
    const width = 640;
    const count = qr.getModuleCount();
    const quiet = 4;
    const cell = Math.max(1, Math.floor((width - 80) / (count + quiet * 2)));
    const size = cell * (count + quiet * 2);
    const offset = Math.floor((width - size) / 2);
    ctx.font = "600 26px Arial, Helvetica, sans-serif";
    const lines = [];
    caption.forEach(function (text) { wrapCanvasText(ctx, text, width - 60).forEach(function (l) { lines.push(l); }); });
    const captionHeight = lines.length ? lines.length * 34 + 24 : 0;
    qrCanvas.width = width;
    qrCanvas.height = offset + size + captionHeight + 16;
    ctx.fillStyle = "#fff";
    ctx.fillRect(0, 0, qrCanvas.width, qrCanvas.height);
    ctx.fillStyle = "#000";
    for (let r = 0; r < count; r++) {
      for (let c = 0; c < count; c++) {
        if (qr.isDark(r, c)) ctx.fillRect(offset + (c + quiet) * cell, offset + (r + quiet) * cell, cell, cell);
      }
    }
    ctx.fillStyle = "#1d2a44";
    ctx.textAlign = "center";
    ctx.font = "700 26px Arial, Helvetica, sans-serif";
    lines.forEach(function (text, index) {
      ctx.fillText(text, width / 2, offset + size + 18 + (index + 1) * 34 - 8);
    });
  }

  function openQrModal(item, trigger) {
    qrReturnFocus = trigger;
    const text = buildQrText(item);
    const location = [item.building, item.room].filter(Boolean).join(" · ");
    const pcName = parsePcSpecification(item.pcModel, item.pcSpecification).name;
    qrCaption = ["No " + (item.no || "-") + (location ? " · " + location : "")];
    if (pcName) qrCaption.push(pcName);
    document.getElementById("qrSubtitle").textContent = "Data nomor " + (item.no || "-") + (location ? " · " + location : "");
    document.getElementById("qrContent").textContent = text;
    const errorEl = document.getElementById("qrError");
    errorEl.hidden = true;
    qrReady = false;
    try {
      drawQr(makeQr(text), qrCaption);
      qrReady = true;
    } catch (error) {
      console.error("Gagal membuat QR Code:", error);
      errorEl.textContent = "Data terlalu panjang untuk dijadikan QR Code. Persingkat spesifikasi atau catatan.";
      errorEl.hidden = false;
      qrCanvas.getContext("2d").clearRect(0, 0, qrCanvas.width, qrCanvas.height);
    }
    document.getElementById("downloadQrButton").disabled = !qrReady;
    document.getElementById("printQrButton").disabled = !qrReady;
    qrModal.hidden = false;
    document.body.style.overflow = "hidden";
    document.getElementById("closeQrButton").focus();
    qrModal.dataset.fileName = "qr-inventaris-" + String(item.no || "data").replace(/[^\w-]+/g, "-") + ".png";
  }

  function closeQrModal() {
    qrModal.hidden = true;
    document.body.style.overflow = "";
    const returnFocus = qrReturnFocus;
    qrReturnFocus = null;
    if (returnFocus && document.contains(returnFocus)) returnFocus.focus();
  }

  document.getElementById("closeQrModalButton").addEventListener("click", closeQrModal);
  document.getElementById("closeQrButton").addEventListener("click", closeQrModal);
  qrModal.addEventListener("click", function (event) { if (event.target === qrModal) closeQrModal(); });
  document.addEventListener("keydown", function (event) {
    if (qrModal.hidden) return;
    if (event.key === "Escape") closeQrModal();
    else if (event.key === "Tab") {
      const focusable = Array.from(qrModal.querySelectorAll("button:not([disabled])"));
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
      else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
    }
  });

  document.getElementById("downloadQrButton").addEventListener("click", function () {
    if (!qrReady) return;
    qrCanvas.toBlob(function (blob) {
      if (!blob) { showNotice("Gagal membuat file PNG."); return; }
      downloadExportFile(blob, qrModal.dataset.fileName || "qr-inventaris.png");
      showNotice("QR Code berhasil diunduh.");
    }, "image/png");
  });

  document.getElementById("printQrButton").addEventListener("click", function () {
    if (!qrReady) return;
    const printWindow = window.open("", "_blank");
    if (!printWindow) { showNotice("Popup diblokir. Izinkan popup untuk mencetak label."); return; }
    const html = "<!DOCTYPE html><html lang=\"id\"><head><meta charset=\"UTF-8\"><title>Label QR Inventaris</title>" +
      "<style>@page{margin:10mm}body{margin:0;display:grid;place-items:start center;font-family:Arial,sans-serif}" +
      "img{width:60mm;height:auto;border:1px dashed #999;padding:2mm}</style></head><body>" +
      "<img alt=\"QR Code inventaris\" src=\"" + qrCanvas.toDataURL("image/png") + "\"></body></html>";
    let started = false;
    function startPrint() {
      if (started || printWindow.closed) return;
      started = true;
      printWindow.focus();
      printWindow.print();
    }
    printWindow.document.open();
    printWindow.document.write(html);
    printWindow.document.close();
    const img = printWindow.document.querySelector("img");
    if (img) img.addEventListener("load", startPrint, { once: true });
    window.setTimeout(startPrint, 800);
  });

  function getExportFileDate() {
    const now = new Date();
    return [
      now.getFullYear(),
      String(now.getMonth() + 1).padStart(2, "0"),
      String(now.getDate()).padStart(2, "0")
    ].join("-");
  }

  function buildExportDocument() {
    function peripheralDetails(label, peripherals) {
      if (!peripherals.length) return "Tidak ada";
      return peripherals.map(function (peripheral, index) {
        const details = [
          peripheral.model,
          peripheral.year ? "Tahun " + peripheral.year : "",
          peripheral.condition ? "Kondisi " + peripheral.condition : ""
        ].filter(Boolean).map(safeText).join(" · ");
        return "<strong>" + label + " " + (index + 1) + ":</strong> " + (details || "Belum diisi");
      }).join("<br>");
    }

    const exportedAt = new Date().toLocaleString("id-ID");
    const tableRows = items.map(function (item, index) {
      const location = [item.building, item.room].filter(Boolean).join(" · ");
      const pcDetails = [
        item.pcYear ? "Tahun " + item.pcYear : "",
        formatPcSpecification(item.pcModel, item.pcSpecification)
      ].filter(Boolean).map(safeText).join("<br>");
      const monitorDetails = [
        item.monitorModel,
        item.monitorYear ? "Tahun " + item.monitorYear : ""
      ].filter(Boolean).map(safeText).join("<br>");
      const printers = Array.isArray(item.printers) ? item.printers : [];
      const scanners = Array.isArray(item.scanners)
        ? item.scanners
        : (item.scannerModel ? [{ model: item.scannerModel, year: item.scannerYear }] : []);
      return "<tr>" +
        "<td>" + safeText(item.no || index + 1) + "</td>" +
        "<td>" + safeText(location || "-") + "</td>" +
        "<td>" + (pcDetails || "-") + "</td>" +
        "<td>" + (monitorDetails || "-") + "</td>" +
        "<td>" + peripheralDetails("Printer", printers) + "</td>" +
        "<td>" + peripheralDetails("Scanner", scanners) + "</td>" +
        "<td>" + safeText(item.condition || "Belum diisi") + "</td>" +
        "<td>" + safeText(item.notes || "-") + "</td>" +
      "</tr>";
    }).join("");

    return "<!DOCTYPE html><html lang=\"id\"><head><meta charset=\"UTF-8\">" +
      "<title>Laporan Inventaris Tim IT</title><style>" +
      "@page{size:A4 landscape;margin:12mm}" +
      "body{font-family:Arial,Helvetica,sans-serif;color:#1d2a44;font-size:10pt}" +
      "h1{margin:0 0 6px;color:#1f4e79;font-size:20pt}" +
      ".meta{margin:0 0 16px;color:#52647c;font-size:9pt}" +
      "table{width:100%;border-collapse:collapse;table-layout:fixed}" +
      "th{padding:8px 6px;background:#1f4e79;color:#fff;text-align:left;font-size:8pt}" +
      "td{padding:7px 6px;border:1px solid #d9e4f2;vertical-align:top;overflow-wrap:anywhere;font-size:8pt}" +
      "tbody tr:nth-child(even){background:#f2f6fc}" +
      "th:first-child,td:first-child{width:4%}" +
      "th:nth-child(2),td:nth-child(2){width:13%}" +
      "th:nth-child(3),td:nth-child(3){width:20%}" +
      "th:nth-child(4),td:nth-child(4){width:11%}" +
      "th:nth-child(5),td:nth-child(5),th:nth-child(6),td:nth-child(6){width:17%}" +
      "th:nth-child(7),td:nth-child(7){width:9%}" +
      "th:nth-child(8),td:nth-child(8){width:9%}" +
      "thead{display:table-header-group}tr{break-inside:avoid;page-break-inside:avoid}" +
      "</style></head><body>" +
      "<h1>Laporan Inventaris Aset Tim IT</h1>" +
      "<p class=\"meta\">Tanggal ekspor: " + safeText(exportedAt) + " · Total data: " + items.length.toLocaleString("id-ID") + "</p>" +
      "<table><thead><tr><th>No</th><th>Gedung / Ruangan</th><th>PC &amp; Spesifikasi</th><th>Monitor</th><th>Printer</th><th>Scanner</th><th>Kondisi PC</th><th>Catatan</th></tr></thead>" +
      "<tbody>" + tableRows + "</tbody></table></body></html>";
  }

  function downloadExportFile(blob, fileName) {
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = fileName;
    document.body.appendChild(link);
    link.click();
    link.remove();
    window.setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
  }

  function exportWord() {
    const documentHtml = "\ufeff" + buildExportDocument();
    const documentBlob = new Blob([documentHtml], { type: "application/msword;charset=utf-8" });
    downloadExportFile(documentBlob, "inventaris-" + getExportFileDate() + ".doc");
    showNotice("Dokumen Word berhasil diunduh.");
  }

  function exportPdf() {
    const printWindow = window.open("", "_blank");
    if (!printWindow) {
      showNotice("Popup diblokir. Izinkan popup untuk membuat PDF.");
      return;
    }
    let printStarted = false;
    function startPrint() {
      if (printStarted || printWindow.closed) return;
      printStarted = true;
      printWindow.focus();
      printWindow.print();
    }
    printWindow.addEventListener("load", startPrint, { once: true });
    printWindow.document.open();
    printWindow.document.write(buildExportDocument());
    printWindow.document.close();
    window.setTimeout(startPrint, 1000);
    showNotice("Pilih “Simpan sebagai PDF” pada dialog cetak.");
  }

  function openExportModal() {
    exportModal.hidden = false;
    document.body.style.overflow = "hidden";
    exportModal.querySelector("[data-export-format]").focus();
  }

  function closeExportModal() {
    exportModal.hidden = true;
    document.body.style.overflow = "";
    document.getElementById("exportButton").focus();
  }

  async function exportExcel() {
    if (items.length === 0) {
      showNotice("Belum ada data untuk diekspor.");
      return;
    }
    const exportButton = document.getElementById("exportButton");
    exportButton.disabled = true;
    try {
      if (window.location.protocol === "file:") {
        throw new Error("Buka aplikasi melalui server untuk mengunduh file Excel.");
      }
      const response = await fetch(new URL("/api/export", window.location.href), { cache: "no-store" });
      if (!response.ok) {
        const responseText = await response.text();
        let message = responseText;
        try {
          const errorPayload = JSON.parse(responseText);
          message = errorPayload.error || message;
        } catch (_) {}
        throw new Error(message || "Server gagal menyiapkan file Excel.");
      }
      const workbook = await response.blob();
      if (workbook.size === 0) throw new Error("File Excel kosong.");
      downloadExportFile(workbook, "inventaris-" + getExportFileDate() + ".xlsx");
      showNotice("File Excel berhasil diunduh.");
    } catch (error) {
      console.error("Gagal mengekspor file Excel:", error);
      showNotice("Gagal mengekspor Excel. " + error.message);
    } finally {
      exportButton.disabled = false;
    }
  }

  document.getElementById("exportButton").addEventListener("click", function () {
    if (items.length === 0) {
      showNotice("Belum ada data untuk diekspor.");
      return;
    }
    openExportModal();
  });

  exportModal.querySelector(".export-options").addEventListener("click", function (event) {
    const option = event.target.closest("[data-export-format]");
    if (!option) return;
    const format = option.dataset.exportFormat;
    if (format === "excel") {
      closeExportModal();
      exportExcel();
    } else if (format === "pdf") {
      exportPdf();
      closeExportModal();
    } else if (format === "word") {
      exportWord();
      closeExportModal();
    }
  });
  document.getElementById("closeExportModalButton").addEventListener("click", closeExportModal);
  exportModal.addEventListener("click", function (event) {
    if (event.target === exportModal) closeExportModal();
  });
  document.addEventListener("keydown", function (event) {
    if (!exportModal.hidden && event.key === "Escape") closeExportModal();
  });

  document.getElementById("manualBookButton").addEventListener("click", function () {
    manualBookModal.hidden = false;
    document.getElementById("closeManualBookButton").focus();
  });
  document.getElementById("closeManualBookButton").addEventListener("click", function () {
    manualBookModal.hidden = true;
    document.getElementById("manualBookButton").focus();
  });
  manualBookModal.addEventListener("click", function (event) {
    if (event.target === manualBookModal) {
      manualBookModal.hidden = true;
      document.getElementById("manualBookButton").focus();
    }
  });

  document.getElementById("today").textContent = new Intl.DateTimeFormat("id-ID", {
    weekday: "long", day: "numeric", month: "long", year: "numeric"
  }).format(new Date());
  resetForm();
  render();
  let appStarted = false;
  function startApp() {
    if (appStarted) return;
    appStarted = true;
    loadItems(true);
    // Pembaruan otomatis tanpa reload: cek server tiap 5 detik saat tab aktif,
    // dan langsung cek ulang ketika tab dibuka kembali atau koneksi pulih.
    const AUTO_REFRESH_MS = 5000;
    window.setInterval(function () {
      if (!document.hidden) loadItems(false, true);
    }, AUTO_REFRESH_MS);
    document.addEventListener("visibilitychange", function () {
      if (!document.hidden) loadItems(false, true);
    });
    window.addEventListener("focus", function () { loadItems(false, true); });
    window.addEventListener("online", function () { loadItems(false, true); });
    detectPcSpecs(false, true, true, false);
  }

  // ===== Kode akses =====
  // Kode tidak disimpan sebagai teks biasa, hanya hash SHA-256-nya.
  const ACCESS_CODE_HASH = "b06dae6ba336fd3c83229c14bf2be3cc28f8538b371f705d91b6598afd7136b4";
  // Sesi tidak disimpan. Kunci hanya terbuka selama halaman ini hidup: menutup tab/browser, membuka
  // ulang tab, atau duplikat tab selalu meminta kode lagi. Hanya muat ulang (F5) yang dimaafkan,
  // lewat penanda singkat yang ditulis saat halaman akan ditinggalkan.
  const ACCESS_RELOAD_KEY = "inventarisAccessReload";
  const ACCESS_RELOAD_GRACE_MS = 5000;
  let accessUnlocked = false;
  const ACCESS_MAX_ATTEMPTS = 5;
  const ACCESS_LOCK_SECONDS = 30;
  const accessGate = document.getElementById("accessGate");
  const accessCard = document.getElementById("accessCard");
  const accessForm = document.getElementById("accessForm");
  const accessInput = document.getElementById("accessCode");
  const accessError = document.getElementById("accessError");
  const accessSubmit = document.getElementById("accessSubmit");
  const accessToggle = document.getElementById("accessToggle");
  let accessFailures = 0;
  let accessLockTimer = null;

  // SHA-256 murni JavaScript, karena crypto.subtle tidak tersedia pada http:// di jaringan intranet.
  function sha256Hex(message) {
    const K = [
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ];
    const H = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    const bytes = Array.from(new TextEncoder().encode(message));
    const bitLength = bytes.length * 8;
    bytes.push(0x80);
    while (bytes.length % 64 !== 56) bytes.push(0);
    const high = Math.floor(bitLength / 0x100000000);
    const low = bitLength >>> 0;
    [high, low].forEach(function (word) {
      bytes.push((word >>> 24) & 255, (word >>> 16) & 255, (word >>> 8) & 255, word & 255);
    });
    const rotr = function (x, n) { return (x >>> n) | (x << (32 - n)); };
    for (let offset = 0; offset < bytes.length; offset += 64) {
      const w = new Array(64);
      for (let t = 0; t < 16; t++) {
        w[t] = ((bytes[offset + t * 4] << 24) | (bytes[offset + t * 4 + 1] << 16) | (bytes[offset + t * 4 + 2] << 8) | bytes[offset + t * 4 + 3]) | 0;
      }
      for (let t = 16; t < 64; t++) {
        const s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ (w[t - 15] >>> 3);
        const s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ (w[t - 2] >>> 10);
        w[t] = (w[t - 16] + s0 + w[t - 7] + s1) | 0;
      }
      let a = H[0], b = H[1], c = H[2], d = H[3], e = H[4], f = H[5], g = H[6], h = H[7];
      for (let t = 0; t < 64; t++) {
        const S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        const ch = (e & f) ^ (~e & g);
        const temp1 = (h + S1 + ch + K[t] + w[t]) | 0;
        const S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        const maj = (a & b) ^ (a & c) ^ (b & c);
        const temp2 = (S0 + maj) | 0;
        h = g; g = f; f = e; e = (d + temp1) | 0; d = c; c = b; b = a; a = (temp1 + temp2) | 0;
      }
      H[0] = (H[0] + a) | 0; H[1] = (H[1] + b) | 0; H[2] = (H[2] + c) | 0; H[3] = (H[3] + d) | 0;
      H[4] = (H[4] + e) | 0; H[5] = (H[5] + f) | 0; H[6] = (H[6] + g) | 0; H[7] = (H[7] + h) | 0;
    }
    return H.map(function (value) { return (value >>> 0).toString(16).padStart(8, "0"); }).join("");
  }

  function unlockApp() {
    accessUnlocked = true;
    const shell = document.getElementById("appShell");
    shell.inert = false;
    shell.removeAttribute("inert");
    shell.removeAttribute("aria-hidden");
    document.body.classList.remove("locked");
    accessGate.hidden = true;
    accessInput.value = "";
    startApp();
  }

  function showAccessError(message) {
    accessError.textContent = message;
    accessError.hidden = false;
  }

  function startAccessLock() {
    let remaining = ACCESS_LOCK_SECONDS;
    accessInput.disabled = true;
    accessSubmit.disabled = true;
    function tick() {
      if (remaining <= 0) {
        window.clearInterval(accessLockTimer);
        accessFailures = 0;
        accessInput.disabled = false;
        accessSubmit.disabled = false;
        accessSubmit.textContent = "Masuk";
        accessError.hidden = true;
        accessInput.focus();
        return;
      }
      accessSubmit.textContent = "Coba lagi dalam " + remaining + " detik";
      showAccessError("Terlalu banyak percobaan salah.");
      remaining -= 1;
    }
    tick();
    accessLockTimer = window.setInterval(tick, 1000);
  }

  accessToggle.addEventListener("click", function () {
    const show = accessInput.type === "password";
    accessInput.type = show ? "text" : "password";
    accessToggle.textContent = show ? "Sembunyikan" : "Tampilkan";
    accessToggle.setAttribute("aria-pressed", String(show));
    accessInput.focus();
  });

  accessForm.addEventListener("submit", function (event) {
    event.preventDefault();
    if (accessInput.disabled) return;
    const code = accessInput.value.trim();
    if (!code) {
      showAccessError("Kode akses wajib diisi.");
      accessInput.focus();
      return;
    }
    if (sha256Hex(code) === ACCESS_CODE_HASH) {
      unlockApp();
      return;
    }
    accessFailures += 1;
    accessInput.value = "";
    accessCard.classList.remove("shake");
    void accessCard.offsetWidth;
    accessCard.classList.add("shake");
    if (accessFailures >= ACCESS_MAX_ATTEMPTS) {
      startAccessLock();
    } else {
      showAccessError("Kode akses salah. Silakan coba lagi.");
      accessInput.focus();
    }
  });

  function isReloadNavigation() {
    try {
      const entry = performance.getEntriesByType("navigation")[0];
      if (entry) return entry.type === "reload";
      return performance.navigation && performance.navigation.type === 1;
    } catch (error) { return false; }
  }

  // Saat halaman ditinggalkan (tutup tab, reload, pindah halaman) tulis penanda singkat.
  window.addEventListener("pagehide", function () {
    try {
      if (accessUnlocked) sessionStorage.setItem(ACCESS_RELOAD_KEY, String(Date.now()));
      else sessionStorage.removeItem(ACCESS_RELOAD_KEY);
    } catch (error) { /* penyimpanan tidak tersedia */ }
  });
  // Halaman yang dipulihkan dari cache tombol Back/Forward dikunci ulang dengan memuat ulang.
  window.addEventListener("pageshow", function (event) {
    if (event.persisted && accessUnlocked) window.location.reload();
  });

  let reloadStamp = 0;
  try {
    reloadStamp = Number(sessionStorage.getItem(ACCESS_RELOAD_KEY)) || 0;
    sessionStorage.removeItem(ACCESS_RELOAD_KEY);
  } catch (error) { reloadStamp = 0; }
  if (isReloadNavigation() && reloadStamp && Date.now() - reloadStamp < ACCESS_RELOAD_GRACE_MS) unlockApp();
  else accessInput.focus();
}());
