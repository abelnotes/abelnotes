typedef ConvertResult = ({int converted, int failed, String? error});
typedef Turn = (String from, String to);
List<Turn> vaultPending((List<String>, bool) args) => const [];
ConvertResult vaultConvert((List<Turn>, bool) args) =>
    (converted: 0, failed: 0, error: null);
