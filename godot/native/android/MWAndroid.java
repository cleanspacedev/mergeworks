package com.mergeworks.android;

import android.app.Activity;
import android.os.Build;
import android.view.HapticFeedbackConstants;
import android.view.View;

import androidx.annotation.NonNull;

import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClient.BillingResponseCode;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Queue;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;

/**
 * Google Play's side of the game: buying, and the finer taps. It speaks the same JSON messages as the
 * iPhone add-on (native/apple.mm), so scripts/core/store.gd is the same on both.
 *
 * Google keeps a purchase open until it is "consumed". That only happens after the game says "finish",
 * which it says once the gems are in the save on the phone. An open purchase is sent again at every
 * start and every return to the game, so one that ends late or after a crash still arrives. Google
 * gives the money back by itself when a purchase stays open for three days.
 */
public class MWAndroid extends GodotPlugin implements PurchasesUpdatedListener, BillingClientStateListener {
	private final Queue<String> out = new ConcurrentLinkedQueue<>();
	private final Map<String, ProductDetails> known = new ConcurrentHashMap<>();
	private final List<String> wanted = Collections.synchronizedList(new ArrayList<>());
	private BillingClient client;
	private boolean connecting = false;
	private volatile String buying = "";

	public MWAndroid(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "MWAndroid";
	}

	// ------------------------------------------------------------------ messages
	@UsedByGodot
	public String poll() {
		String m = out.poll();
		return m == null ? "" : m;
	}

	@UsedByGodot
	public void send(String message) {
		runOnUiThread(() -> {
			try {
				handle(new JSONObject(message));
			} catch (JSONException e) {
				// not a message of ours
			}
		});
	}

	private void handle(JSONObject m) throws JSONException {
		switch (m.optString("do")) {
			case "products": {
				JSONArray ids = m.getJSONArray("ids");
				synchronized (wanted) {
					wanted.clear();
					for (int i = 0; i < ids.length(); i++) {
						wanted.add(ids.getString(i));
					}
				}
				if (ready()) {
					askPrices();
				} else {
					connect();
				}
				break;
			}
			case "buy":
				buy(m.getString("id"));
				break;
			case "finish":
				finish(m.optString("tx"));
				break;
			case "restore":
				restore();
				break;
			case "haptic":
				haptic(m.optString("kind"));
				break;
			default:                        // Game Center and the keychain are Apple's
				break;
		}
	}

	private static JSONObject event(String name) {
		JSONObject o = new JSONObject();
		put(o, "ev", name);
		return o;
	}

	private static void put(JSONObject o, String k, Object v) {
		try {
			o.put(k, v);
		} catch (JSONException e) {
			throw new IllegalStateException(e);
		}
	}

	private void say(JSONObject o) {
		out.add(o.toString());
	}

	// ------------------------------------------------------------------ Google Play
	private boolean ready() {
		return client != null && client.isReady();
	}

	private void connect() {
		if (connecting) {
			return;
		}
		if (client == null) {
			Activity a = getActivity();
			if (a == null) {
				return;
			}
			client = BillingClient.newBuilder(a.getApplicationContext())
					.setListener(this)
					.enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
					.enableAutoServiceReconnection()
					.build();
		}
		connecting = true;
		client.startConnection(this);
	}

	@Override
	public void onBillingSetupFinished(@NonNull BillingResult r) {
		connecting = false;
		if (r.getResponseCode() == BillingResponseCode.OK) {
			askPrices();
			sendOpen("purchased", null);
		} else {                            // no Play Store here, or nobody signed in: the shop says so
			JSONObject o = event("products");
			put(o, "list", new JSONArray());
			say(o);
		}
	}

	@Override
	public void onBillingServiceDisconnected() {
		connecting = false;                 // the library connects again by itself at the next question
	}

	private void askPrices() {
		List<QueryProductDetailsParams.Product> ask = new ArrayList<>();
		synchronized (wanted) {
			for (String id : wanted) {
				ask.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(BillingClient.ProductType.INAPP).build());
			}
		}
		if (ask.isEmpty()) {
			return;
		}
		client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(ask).build(), (r, found) -> {
			JSONArray list = new JSONArray();
			if (r.getResponseCode() == BillingResponseCode.OK) {
				for (ProductDetails p : found.getProductDetailsList()) {
					ProductDetails.OneTimePurchaseOfferDetails offer = p.getOneTimePurchaseOfferDetails();
					if (offer == null) {
						continue;
					}
					known.put(p.getProductId(), p);
					JSONObject x = new JSONObject();
					put(x, "id", p.getProductId());
					put(x, "price", offer.getFormattedPrice());
					list.put(x);
				}
			}
			JSONObject o = event("products");
			put(o, "list", list);
			say(o);
		});
	}

	private void buy(String id) {
		ProductDetails p = known.get(id);
		Activity a = getActivity();
		if (p == null || a == null || client == null) {
			failed(id, false);
			return;
		}
		buying = id;
		BillingFlowParams.ProductDetailsParams item = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p).build();
		BillingResult r = client.launchBillingFlow(a, BillingFlowParams.newBuilder().setProductDetailsParamsList(Collections.singletonList(item)).build());
		if (r.getResponseCode() != BillingResponseCode.OK) {
			onPurchasesUpdated(r, null);
		}
	}

	@Override
	public void onPurchasesUpdated(@NonNull BillingResult r, List<Purchase> list) {
		String id = buying;
		switch (r.getResponseCode()) {
			case BillingResponseCode.OK:
				if (list == null || list.isEmpty()) {
					failed(id, true);
				} else {
					for (Purchase p : list) {
						tell(p, "purchased");
					}
				}
				break;
			case BillingResponseCode.USER_CANCELED:
				failed(id, true);
				break;
			case BillingResponseCode.ITEM_ALREADY_OWNED:   // paid for earlier and still open: deliver that one
				sendOpen("purchased", () -> failed(id, false));
				break;
			default:
				failed(id, false);
		}
	}

	private void tell(Purchase p, String state) {
		boolean paid = p.getPurchaseState() == Purchase.PurchaseState.PURCHASED;
		for (String id : p.getProducts()) {
			JSONObject o = event("tx");
			put(o, "product", id);
			put(o, "tx", paid ? p.getPurchaseToken() : "");
			put(o, "state", paid ? state : "waiting");
			say(o);
		}
	}

	private void failed(String id, boolean canceled) {
		JSONObject o = event("tx");
		put(o, "product", id);
		put(o, "tx", "");
		put(o, "state", "failed");
		put(o, "canceled", canceled);
		say(o);
	}

	/** Everything that was paid for and not delivered yet. */
	private void sendOpen(String state, Runnable after) {
		if (client == null) {
			return;
		}
		client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(), (r, list) -> {
			if (r.getResponseCode() == BillingResponseCode.OK) {
				for (Purchase p : list) {
					if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
						tell(p, state);
					}
				}
			}
			if (after != null) {
				after.run();
			}
		});
	}

	private void restore() {
		if (!ready()) {
			connect();
			JSONObject o = event("restored_all");
			put(o, "error", "no connection to Google Play");
			say(o);
			return;
		}
		sendOpen("restored", () -> say(event("restored_all")));
	}

	private void finish(String token) {
		if (token.isEmpty() || client == null) {
			return;
		}
		// When this fails the purchase stays open and is sent again later. The save knows it, so it isn't paid out twice.
		client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(), (r, t) -> { });
	}

	@Override
	public void onMainResume() {
		if (ready()) {
			sendOpen("purchased", null);
		}
	}

	@Override
	public void onMainDestroy() {
		if (client != null) {
			client.endConnection();
			client = null;
			connecting = false;
		}
	}

	// ------------------------------------------------------------------ taps, by the phone's own settings and without a permission
	private void haptic(String kind) {
		Activity a = getActivity();
		if (a == null) {
			return;
		}
		View v = a.getWindow().getDecorView();
		int k = HapticFeedbackConstants.CLOCK_TICK;
		if (kind.equals("medium")) {
			k = HapticFeedbackConstants.VIRTUAL_KEY;
		} else if (kind.equals("heavy")) {
			k = Build.VERSION.SDK_INT >= 30 ? HapticFeedbackConstants.CONFIRM : HapticFeedbackConstants.LONG_PRESS;
		}
		v.performHapticFeedback(k);
	}
}
