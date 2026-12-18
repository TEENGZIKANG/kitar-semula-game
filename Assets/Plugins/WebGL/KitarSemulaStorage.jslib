mergeInto(LibraryManager.library, {
  KitarSemulaStorageGet: function (keyPtr, gameObjectPtr) {
    var key = UTF8ToString(keyPtr);
    var gameObject = UTF8ToString(gameObjectPtr);
    if (!window.indexedDB) {
      SendMessage(gameObject, "OnIndexedDbLoadComplete", "ERROR:IndexedDB is unavailable.");
      return;
    }

    var request = indexedDB.open("KitarSemulaGame", 1);

    request.onupgradeneeded = function (event) {
      var db = event.target.result;
      if (!db.objectStoreNames.contains("playerData")) {
        db.createObjectStore("playerData");
      }
    };

    request.onerror = function () {
      SendMessage(gameObject, "OnIndexedDbLoadComplete", "ERROR:" + request.error);
    };

    request.onsuccess = function () {
      var db = request.result;
      var transaction = db.transaction(["playerData"], "readonly");
      var getRequest = transaction.objectStore("playerData").get(key);

      getRequest.onsuccess = function () {
        SendMessage(gameObject, "OnIndexedDbLoadComplete", getRequest.result || "");
        db.close();
      };

      getRequest.onerror = function () {
        SendMessage(gameObject, "OnIndexedDbLoadComplete", "ERROR:" + getRequest.error);
        db.close();
      };
    };
  },

  KitarSemulaStorageSet: function (keyPtr, valuePtr, gameObjectPtr) {
    var key = UTF8ToString(keyPtr);
    var value = UTF8ToString(valuePtr);
    var gameObject = UTF8ToString(gameObjectPtr);
    if (!window.indexedDB) {
      SendMessage(gameObject, "OnIndexedDbSaveComplete", "ERROR:IndexedDB is unavailable.");
      return;
    }

    var request = indexedDB.open("KitarSemulaGame", 1);

    request.onupgradeneeded = function (event) {
      var db = event.target.result;
      if (!db.objectStoreNames.contains("playerData")) {
        db.createObjectStore("playerData");
      }
    };

    request.onerror = function () {
      SendMessage(gameObject, "OnIndexedDbSaveComplete", "ERROR:" + request.error);
    };

    request.onsuccess = function () {
      var db = request.result;
      var transaction = db.transaction(["playerData"], "readwrite");
      var completed = false;
      var finish = function (result) {
        if (completed) {
          return;
        }
        completed = true;
        SendMessage(gameObject, "OnIndexedDbSaveComplete", result);
      };
      transaction.objectStore("playerData").put(value, key);

      transaction.oncomplete = function () {
        finish("");
        db.close();
      };

      transaction.onerror = function () {
        finish("ERROR:" + transaction.error);
        db.close();
      };

      transaction.onabort = function () {
        finish("ERROR:IndexedDB transaction was aborted.");
        db.close();
      };
    };
  },

  KitarSemulaDownloadPdf: function (base64Ptr, fileNamePtr, callbackObjectPtr) {
    var fileName = UTF8ToString(fileNamePtr);
    var callbackObject = UTF8ToString(callbackObjectPtr);
    try {
      var binary = atob(UTF8ToString(base64Ptr));
      var bytes = new Uint8Array(binary.length);
      for (var i = 0; i < binary.length; i++) {
        bytes[i] = binary.charCodeAt(i);
      }

      var blob = new Blob([bytes], { type: "application/pdf" });
      var url = window.URL.createObjectURL(blob);
      var link = document.createElement("a");
      link.href = url;
      link.download = fileName;
      document.body.appendChild(link);
      link.click();
      link.remove();
      window.setTimeout(function () {
        window.URL.revokeObjectURL(url);
        SendMessage(callbackObject, "OnPdfDownloadResult", "PDF download started.");
      }, 1000);
    } catch (error) {
      window.setTimeout(function () {
        SendMessage(callbackObject, "OnPdfDownloadResult",
          "ERROR:Browser could not start the PDF download: " + error);
      }, 0);
    }
  },

  KitarSemulaStorageRegisterLifecycle: function (gameObjectPtr) {
    var gameObject = UTF8ToString(gameObjectPtr);
    if (typeof SendMessage !== "function") {
      return;
    }

    if (window.kitarSemulaLifecycleRegistered) {
      return;
    }

    window.kitarSemulaLifecycleRegistered = true;
    document.addEventListener("visibilitychange", function () {
      if (document.hidden) {
        SendMessage(gameObject, "OnBrowserLifecycleEvent", "hidden");
      }
    });
    window.addEventListener("pagehide", function () {
      SendMessage(gameObject, "OnBrowserLifecycleEvent", "pagehide");
    });
  }
});
